//
//  SeedData.swift
//  NotesLab
//
//  Created by Auliya Michelle Adhana on 04/12/26.
//

import Fluent

struct SeedData: AsyncMigration {
    func prepare(on database: any Database) async throws {
        let alice = User(username: "alice", password: "alice101")
        try await alice.save(on: database)
        let aliceId = try alice.requireID()

        let aliceNote1 = Note(title: "My first note", content: "Hello, world!", userId: aliceId)
        try await aliceNote1.save(on: database)

        let aliceNote2 = Note(title: "My second note", content: "Hello, sky!", userId: aliceId)
        try await aliceNote2.save(on: database)

        let bob = User(username: "bob", password: "bob202")
        try await bob.save(on: database)
        let bobId = try bob.requireID()

        let bobNote1 = Note(title: "Rawr", content: "Today i rawr", userId: bobId)
        try await bobNote1.save(on: database)

        let bobNote2 = Note(title: "Meow", content: "Today i meow", userId: bobId)
        try await bobNote2.save(on: database)

    }

    func revert(on database: any Database) async throws{
        try await Note.query(on: database).delete()
        try await User.query(on: database).delete()
    }
}
