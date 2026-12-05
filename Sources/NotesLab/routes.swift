import Fluent
import Vapor

struct LoginRequest: Content {
    let username: String
    let password: String
}

struct LoginResponse: Content {
    let token: String
    let userId: Int
    let username: String
}

actor TokenStore {
    private var tokens: [String: Int] = [:]

    func save(token: String, userId: Int){
        tokens[token] = userId
    }

    func userId(for token: String)-> Int?{
        tokens[token]
    }
}

func authenticatedUserId(from req: Request, tokenStore: TokenStore) async throws -> Int{
    guard
        let token = req.headers.bearerAuthorization?.token,
        let userId = await tokenStore.userId(for: token)
    else {
        throw Abort(.unauthorized)
    }

    return userId
}


func routes(_ app: Application) throws {
    let tokenStore = TokenStore()
    let securityLogger = SecurityLogger()
    let detectionEngine = DetectionEngine()
    let loginRateLimiter = LoginRateLimiter()

    let hermesClient: HermesWebhookClient? = {
        guard let url = Environment.get("HERMES_WEBHOOK_URL"),
              let secret = Environment.get("HERMES_WEBHOOK_SECRET")
        else { return nil }
        return HermesWebhookClient(webhookURL: url, secret: secret)
    }()

    if hermesClient == nil {
        app.logger.warning("⚠️ Hermes NOT configured (missing env vars)")
    } else {
        app.logger.info("✅ Hermes webhook configured!")
    }

    app.post("login"){req async throws -> LoginResponse in
        let request = try req.content.decode(LoginRequest.self)
        let sourceIp = req.remoteAddress?.ipAddress ?? "unknown"

        if await loginRateLimiter.isBlocked(ip: sourceIp){
            throw Abort(.tooManyRequests)
        }

        let user = try await User.query(on: req.db)
            .filter(\.$username == request.username)
            .first()

        guard let user, try await req.password.async.verify(request.password, created: user.passwordHash) else {
            let event = SecurityEvent(
                timestamp: ISO8601DateFormatter().string(from: Date()),
                eventType: SecurityEventType.loginFailed,
                attemptedUsername: request.username,
                endpoint: "\(req.method.rawValue) \(req.url.path)",
                httpStatus: 401,
                sourceIp: sourceIp
            )

            await securityLogger.log(event)

            if let alert = await detectionEngine.evaluate(event){
                req.logger.warning("🚨 SECURITY ALERT: \(alert.summary) | Targets: \(alert.targetedUsernames ?? [])")

                if let hermesClient {
                    await hermesClient.send(alert: alert, using: req.client, logger: req.logger)
                }
            }

            await loginRateLimiter.recordFailure(ip: sourceIp)

            throw Abort(.unauthorized)
        }

        let userId = try user.requireID()
        let token = UUID().uuidString
        await tokenStore.save(token: token, userId: userId)
        await loginRateLimiter.reset(ip: sourceIp)
        return LoginResponse(token: token, userId: userId, username: request.username)
    }

    app.get("notes") { req async throws -> [Note] in
        let currentUserId = try await authenticatedUserId(from: req, tokenStore: tokenStore)

        return try await Note.query(on: req.db)
            .filter(\.$userId == currentUserId)
            .all()
    }

    app.get("notes", ":noteId") { req async throws -> Note in
       let currentUserId = try await authenticatedUserId(from: req, tokenStore: tokenStore)

        guard let noteId = req.parameters.get("noteId", as: Int.self) else {
            throw Abort(.badRequest)
        }

        guard let note = try await Note.find(noteId, on: req.db) else {
            throw Abort(.notFound)
        }

        guard note.userId == currentUserId else {
            let event = SecurityEvent(
                timestamp: ISO8601DateFormatter().string(from: Date()),
                eventType: SecurityEventType.unauthorizedObjectAccess,
                actorUserId: currentUserId,
                targetResourceId: noteId,
                ownerUserId: note.userId,
                endpoint: "\(req.method.rawValue) \(req.url.path)",
                httpStatus: 403,
                sourceIp: req.remoteAddress?.ipAddress ?? "unknown")

            await securityLogger.log(event)

            if let alert = await detectionEngine.evaluate(event){
                req.logger.warning("🚨 SECURITY ALERT: \(alert.summary) | Targets: \(alert.targetedResourceIds ?? [])")

                if let hermesClient {
                    await hermesClient.send(alert: alert, using: req.client, logger: req.logger)
                }
            }

            throw Abort(.forbidden)
        }

        return note
    }

}
