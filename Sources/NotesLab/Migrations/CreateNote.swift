//
//  CreateNote.swift
//  NotesLab
//
//  Created by Auliya Michelle Adhana on 04/12/26.
//

import Fluent

struct CreateNote: AsyncMigration {
    func prepare(on database: any Database) async throws {
        try await database.schema(Note.schema)
            .field("id", .int, .identifier(auto: true))
            .field("title", .string, .required)
            .field("content", .string, .required)
            .field("user_id", .int, .required, .references("users", "id"))
            .create()
    }

    func revert(on database: any Database) async throws{
        try await database.schema(Note.schema).delete()
    }
}
