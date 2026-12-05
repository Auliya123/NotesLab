//
//  CreateUser.swift
//  NotesLab
//
//  Created by Auliya Michelle Adhana on 04/12/26.
//

import Fluent

struct CreateUser: AsyncMigration {
    func prepare(on database: any Database) async throws {
        try await database.schema(User.schema)
            .field("id", .int, .identifier(auto: true))
            .field("username", .string, .required)
            .field("password_hash", .string, .required)
            .unique(on: "username")
            .create()
    }

    func revert(on database: any Database) async throws{
        try await database.schema(User.schema).delete()
    }
}
