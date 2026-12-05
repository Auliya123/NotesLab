//
//  Notes.swift
//  NotesLab
//
//  Created by Auliya Michelle Adhana on 04/12/26.
//

import Fluent
import Vapor

final class Note: Model, Content, @unchecked Sendable {
    static let schema = "notes"

    @ID(custom: .id)
    var id: Int?

    @Field(key: "title")
    var title: String

    @Field(key: "content")
    var content: String

    @Field(key: "user_id")
    var userId: Int

    init() {}

    init(id: Int? = nil, title: String, content: String, userId: Int) {
        self.id = id
        self.title = title
        self.content = content
        self.userId = userId
    }
}
