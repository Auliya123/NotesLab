//
//  SecurityLogger.swift
//  NotesLab
//
//  Created by Auliya Michelle Adhana on 05/12/26.
//

import Foundation

struct SecurityEvent: Codable, Sendable {
    let timestamp: String
    let eventType: SecurityEventType
    let actorUserId: Int?
    let targetResourceId: Int?
    let ownerUserId: Int?
    let attemptedUsername: String?
    let endpoint: String
    let httpStatus: Int
    let sourceIp: String

    init(
        timestamp: String,
        eventType: SecurityEventType,
        actorUserId: Int? = nil,
        targetResourceId: Int? = nil,
        ownerUserId: Int? = nil,
        attemptedUsername: String? = nil,
        endpoint: String,
        httpStatus: Int,
        sourceIp: String
    ) {
        self.timestamp = timestamp
        self.eventType = eventType
        self.actorUserId = actorUserId
        self.targetResourceId = targetResourceId
        self.ownerUserId = ownerUserId
        self.attemptedUsername = attemptedUsername
        self.endpoint = endpoint
        self.httpStatus = httpStatus
        self.sourceIp = sourceIp
    }
}

actor SecurityLogger{
    private let fileUrl: URL
    private let encoder: JSONEncoder

    init(filePath: String = "security_events.jsonl") {
        self.fileUrl = URL(fileURLWithPath: filePath)
        self.encoder = JSONEncoder()
    }

    func log(_ event: SecurityEvent) {
        guard let data = try? encoder.encode(event),
              var line = String(data: data, encoding: .utf8)
        else {return}

        line += "\n"

        if !FileManager.default.fileExists(atPath: fileUrl.path) {
            FileManager.default.createFile(atPath: fileUrl.path, contents: nil, attributes: nil)
        }

        if let handle = try? FileHandle(forWritingTo: fileUrl) {
            _ = try? handle.seekToEnd()

            if let lineData = line.data(using: .utf8){
                try? handle.write(contentsOf: lineData)
            }

            try? handle.close()
        }
    }
}


