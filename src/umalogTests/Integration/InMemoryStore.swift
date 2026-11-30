//
//  InMemoryStore.swift
//  umalogTests
//
//  Created by neko3cs on 2026/11/30.
//

import SwiftData
@testable import umalog

/// インテグレーションテスト用のインメモリのストア。テストごとに作り、端末のストアを使わない。
enum InMemoryStore {
    /// アプリと同じスキーマのインメモリのコンテナを作る。
    /// - Note: `.mainContext` を使う間、返したコンテナを `let` に保持しておくこと。インラインで使うとコンテナがすぐに解放される。
    /// - Returns: 空のコンテナ。
    /// - Throws: コンテナを作れなかったときのエラー。
    static func makeContainer() throws -> ModelContainer {
        let schema = Schema([Race.self, Bet.self, BetSelection.self, RaceEntry.self, Venue.self, TicketType.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, configurations: [config])
    }
}
