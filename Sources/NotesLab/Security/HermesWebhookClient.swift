//
//  HermesWebhookClient.swift
//  NotesLab
//
//  Created by Auliya Michelle Adhana on 05/12/26.
//

import Foundation
import Vapor
import NIOFoundationEssentialsCompat

struct HermesWebhookClient: Sendable {
    let webhookURL: String
    let secret: String

    func send(alert: SecurityAlert, using client: any Client, logger: Logger) async {
        guard let bodyData = try? JSONEncoder().encode(alert) else { return }

        let timestamp = String(Int(Date().timeIntervalSince1970))

        // Signing message format required by Hermes V2: "<timestamp>.<raw_json_body>"
        var messageData = Data("\(timestamp).".utf8)
        messageData.append(bodyData)

        //  Wrap shared secret as a cryptographic key
        let key = SymmetricKey(data: Data(secret.utf8))

        // Compute HMAC-SHA256 over "<timestamp>.<raw_json_body>"
        let mac = HMAC<SHA256>.authenticationCode(for: messageData, using: key)

        // Convert raw signature bytes into a lowercase hex string (e.g. "a3f9...")
        let signature = mac.map { String(format: "%02x", $0) }.joined()

        do {
            let response = try await client.post(URI(string: webhookURL)) { req in
                req.headers.replaceOrAdd(name: "Content-Type", value: "application/json")
                req.headers.replaceOrAdd(name: "X-Webhook-Timestamp", value: timestamp)
                req.headers.replaceOrAdd(name: "X-Webhook-Signature-V2", value: signature)
                req.body = .init(data: bodyData)
            }
            logger.info("📡 Sent alert to Hermes -> HTTP \(response.status.code)")
        } catch {
            logger.error("❌ Failed to send alert to Hermes: \(error)")
        }
    }
}
