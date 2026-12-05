//
//  SecurityAlert.swift
//  NotesLab
//
//  Created by Auliya Michelle Adhana on 05/12/26.
//

import Foundation

struct SecurityAlert: Codable, Sendable{
    let alertId: String
    let timestamp: String
    let ruleName: String
    let severity: String
    let actorUserId: Int
    let attemptCount: Int
    let targetedResourceIds: [Int]
    let summary: String
}

public enum SecurityEventType: String, Codable, Sendable {
    case unauthorizedObjectAccess = "UNAUTHORIZED_OBJECT_ACCESS"
    case loginFailed = "LOGIN_FAILED"
}

actor DetectionEngine {
    private let threshold: Int = 3
    private let windowSeconds: TimeInterval = 60
    private let cooldownSeconds: TimeInterval = 60

    // Stores recent (date, resourceId) attempts per actorUserId
    private var recentAttempts: [Int: [(date: Date, resourceId: Int)]] = [:]
    // Stores the last time we alerted for each actorUserId
    private var lastAlertTime: [Int: Date] = [:]

    func evaluate(_ event: SecurityEvent) -> SecurityAlert? {
        var securityAlert: SecurityAlert? = nil

        switch event.eventType {
        case .unauthorizedObjectAccess:
            securityAlert = evaluateIDOR(event)
        default:
            securityAlert = nil
        }

        return securityAlert
    }

    private func evaluateIDOR(_ event: SecurityEvent) -> SecurityAlert? {

        let now = Date()
        let actorId = event.actorUserId

        var attempts = recentAttempts[actorId, default: []]
        attempts.append((date: now, resourceId: event.targetResourceId))

        // Keep ONLY attempts within the last `windowSeconds` (60s)
        attempts = attempts.filter { now.timeIntervalSince($0.date) <= windowSeconds }
        recentAttempts[actorId] = attempts

        guard attempts.count >= threshold else { return nil}


        if let lastAlert = lastAlertTime[actorId],
           now.timeIntervalSince(lastAlert) < cooldownSeconds {
            return nil
        }
        lastAlertTime[actorId] = now


        let targetIds = Array(Set(attempts.map(\.resourceId))).sorted()
        return SecurityAlert(
            alertId: UUID().uuidString,
            timestamp: ISO8601DateFormatter().string(from: now),
            ruleName: "IDOR_PROBING_DETECTED",
            severity: "HIGH",
            actorUserId: actorId,
            attemptCount: attempts.count,
            targetedResourceIds: targetIds,
            summary: "User \(actorId) made \(attempts.count) unauthorized note access attempts within \(Int(windowSeconds))s."
        )

    }
}
