//
//  MemoMarkdownViewTests.swift
//  umalogTests
//
//  Created by neko3cs on 2026/12/24.
//

import Network
import SwiftUI
import Synchronization
import Testing
import UIKit
@testable import umalog

/// メモの表示。画像の URL が書かれていても、端末の外へ通信しない。
@MainActor
struct メモ表示Test {
    @Test(arguments: [
        ("画像だけの段落", "![馬場](URL)"),
        ("リンク付きの画像", "[![馬場](URL)](https://example.com)"),
        ("画像が並ぶ段落", "![馬場](URL) ![馬体](URL)"),
        ("文中の画像", "馬場は ![馬場](URL) のとおり"),
        ("見出しの画像", "# 馬場 ![馬場](URL)"),
        ("表の画像", "| 馬場 |\n| --- |\n| ![馬場](URL) |"),
    ])
    func メモに画像があっても配信元に接続しない(_: String, memo: String) async throws {
        let server = try await ConnectionRecorder()
        defer { server.stop() }
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        defer { window.isHidden = true }
        window.rootViewController = UIHostingController(
            rootView: MemoMarkdownView(memo: memo.replacingOccurrences(of: "URL", with: server.imageURL)),
        )
        window.isHidden = false

        // 接続が来たらすぐに失敗とし、来なければ読み込みが始まるのに十分な時間だけ待つ
        for _ in 0 ..< 20 where !server.isConnected {
            try await Task.sleep(for: .milliseconds(100))
        }

        #expect(!server.isConnected)
    }
}

/// 画像の配信元の代わりに端末内で待ち受け、接続が来たかどうかを記録する。
private final class ConnectionRecorder: Sendable {
    /// 端末内の空きポートで待ち受けるリスナー。
    private let listener: NWListener
    /// 接続が 1 回でも来たかどうか。
    private let connected = Mutex(false)

    /// 接続が 1 回でも来たかどうか。
    var isConnected: Bool {
        connected.withLock { $0 }
    }

    /// このリスナーを指す画像の URL。
    var imageURL: String {
        "https://127.0.0.1:\(listener.port?.rawValue ?? 0)/image.png"
    }

    /// 待ち受けを始め、接続を受け付けられる状態になるまで待つ。
    init() async throws {
        listener = try NWListener(using: .tcp)
        listener.newConnectionHandler = { [weak self] connection in
            self?.connected.withLock { $0 = true }
            connection.cancel()
        }
        let (states, continuation) = AsyncStream.makeStream(of: NWListener.State.self)
        listener.stateUpdateHandler = { continuation.yield($0) }
        listener.start(queue: .global())
        for await state in states {
            if case .ready = state {
                return
            }
            if case let .failed(error) = state {
                throw error
            }
        }
    }

    /// 待ち受けをやめる。
    func stop() {
        listener.cancel()
    }
}
