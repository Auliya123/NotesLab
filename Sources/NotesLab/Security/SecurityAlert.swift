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
    let actorUserId: Int?
    let sourceIp: String?
    let attemptCount: Int
    let targetedResourceIds: [Int]?
    let targetedUsernames: [String]?
    let summary: String
}

public enum SecurityEventType: String, Codable, Sendable {
    case unauthorizedObjectAccess = "UNAUTHORIZED_OBJECT_ACCESS"
    case loginFailed = "LOGIN_FAILED"
}

actor DetectionEngine {
    private let idorThreshold: Int = 3
    private let bruteForceThreshold: Int = 5
    
    private let windowSeconds: TimeInterval = 60
    private let cooldownSeconds: TimeInterval = 60
    
    // Stores recent (date, resourceId) attempts per actorUserId
    private var recentIdorAttempts: [Int: [(date: Date, resourceId: Int)]] = [:]
    // Stores the last time we alerted for each actorUserId
    private var lastIdorAlertTime: [Int: Date] = [:]
    
    private var recentBruteForceAttempts: [String: [(date: Date, username: String)]] = [:]
    private var lastBruteForceAlertTime: [String: Date] = [:]
    
    func evaluate(_ event: SecurityEvent) -> SecurityAlert? {
        switch event.eventType {
        case .unauthorizedObjectAccess:
            return evaluateIDOR(event)
        case .loginFailed:
            return evaluateBruteForce(event)
        }
    }
    
    private func evaluateIDOR(_ event: SecurityEvent) -> SecurityAlert? {
        
        guard let actorId = event.actorUserId, let targetResourceId = event.targetResourceId else {
            return nil
        }
        
        let now = Date()
        
        var attempts = recentIdorAttempts[actorId, default: []]
        attempts.append((date: now, resourceId: targetResourceId))
        
        // Keep ONLY attempts within the last `windowSeconds` (60s)
        attempts = attempts.filter { now.timeIntervalSince($0.date) <= windowSeconds }
        recentIdorAttempts[actorId] = attempts
        
        guard attempts.count >= idorThreshold else { return nil}
        
        
        if let lastAlert = lastIdorAlertTime[actorId],
           now.timeIntervalSince(lastAlert) < cooldownSeconds {
            return nil
        }
        lastIdorAlertTime[actorId] = now
        
        
        let targetIds = Array(Set(attempts.map(\.resourceId))).sorted()
        return SecurityAlert(
            alertId: UUID().uuidString,
            timestamp: ISO8601DateFormatter().string(from: now),
            ruleName: "IDOR_PROBING_DETECTED",
            severity: "HIGH",
            actorUserId: actorId,
            sourceIp: event.sourceIp,
            attemptCount: attempts.count,
            targetedResourceIds: targetIds,
            targetedUsernames: nil,
            summary: "User \(actorId) made \(attempts.count) unauthorized note access attempts within \(Int(windowSeconds))s."
        )
    }
    
    private func evaluateBruteForce(_ event: SecurityEvent) -> SecurityAlert? {
        let now = Date()
        let sourceIp = event.sourceIp
        let username = event.attemptedUsername ?? "unknown"
        
        var attempts = recentBruteForceAttempts[sourceIp, default: []]
        attempts.append((date: now, username: username))
        attempts = attempts.filter{ now.timeIntervalSince($0.date) <= windowSeconds}
        recentBruteForceAttempts[sourceIp] = attempts
        
        guard attempts.count >= bruteForceThreshold else { return nil}
        
        if let lastAlert = lastBruteForceAlertTime[sourceIp],
           now.timeIntervalSince(lastAlert) < cooldownSeconds {
            return nil
        }
        lastBruteForceAlertTime[sourceIp] = now
        
        let targetIds = Array(Set(attempts.map(\.username))).sorted()
        let usernames = Array(Set(attempts.map(\.username))).sorted()
        return SecurityAlert(
            alertId: UUID().uuidString,
            timestamp: ISO8601DateFormatter().string(from: now),
            ruleName: "BRUTE_FORCE_LOGIN_DETECTED",
            severity: "HIGH",
            actorUserId: nil,
            sourceIp: sourceIp,
            attemptCount: attempts.count,
            targetedResourceIds: nil,
            targetedUsernames: usernames,
            summary: "IP \(sourceIp) made \(attempts.count) failed login attempts (usernames: \(usernames.joined(separator: ", "))) within \(Int(windowSeconds))s."
        )
    }
}
