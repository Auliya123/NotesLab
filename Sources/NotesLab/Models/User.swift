//
//  User.swift
//  NotesLab
//
//  Created by Auliya Michelle Adhana on 04/12/26.
//

import Fluent
import Vapor

final class User: Model, Content, @unchecked Sendable {
    static let schema = "users"
    
    @ID(custom: .id)
    var id: Int?

    @Field(key: "username")
    var username: String
    
    @Field(key: "password_hash")
    var passwordHash: String

    init() {}

    init(id: Int? = nil, username: String, passwordHash: String) {
        self.id = id
        self.username = username
        self.passwordHash = passwordHash
    }
}
