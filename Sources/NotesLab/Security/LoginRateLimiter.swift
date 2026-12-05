//
//  LoginRateLimiter.swift
//  NotesLab
//
//  Created by Auliya Michelle Adhana on 05/12/26.
//
import Foundation

actor LoginRateLimiter {
    private let bruteForceThreshold: Int = 5
    private let windowSeconds: TimeInterval = 60
    private let cooldownSeconds: TimeInterval = 60
    
    private var lockedUntil: [String: Date] = [:]
    private var recentBruteForceAttempts: [String: [Date]] = [:]

    func isBlocked(ip: String) -> Bool {
        guard let expiry = lockedUntil[ip] else { return false }
        let now = Date()

        if now < expiry{
            return true
        } else{
            lockedUntil.removeValue(forKey: ip)
            return false
        }
    }

    func recordFailure(ip: String) {
        let now = Date()

        var attempts = recentBruteForceAttempts[ip, default: []]
        attempts.append(now)

        // Keep ONLY attempts within the last `windowSeconds` (60s)
        attempts = attempts.filter { now.timeIntervalSince($0) <= windowSeconds }
        recentBruteForceAttempts[ip] = attempts

        guard attempts.count >= bruteForceThreshold else { return }

        lockedUntil[ip] = now.addingTimeInterval(cooldownSeconds)
        recentBruteForceAttempts.removeValue(forKey: ip)
    }

    func reset(ip: String) {
        recentBruteForceAttempts.removeValue(forKey: ip)
        lockedUntil.removeValue(forKey: ip)
    }
}
