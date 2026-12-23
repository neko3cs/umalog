//
//  MemoMarkdownView.swift
//  umalog
//
//  Created by neko3cs on 2026/12/24.
//

import MarkdownUI
import SwiftUI

/// メモの Markdown を表示するビュー。
/// - Note: 端末の外へ通信しないよう、画像は読み込まずにアイコンで示す。MarkdownUI の既定は画像の URL を取得するため、
///   段落の画像と文中の画像の両方の読み込み方を差し替える。
struct MemoMarkdownView: View {
    /// 表示する Markdown の本文。
    let memo: String

    var body: some View {
        Markdown(memo)
            .markdownImageProvider(PlaceholderImageProvider())
            .markdownInlineImageProvider(PlaceholderImageProvider())
    }
}

/// 画像を読み込まず、画像があることを示すアイコンを返す。
private struct PlaceholderImageProvider: ImageProvider, InlineImageProvider {
    /// 段落に置かれた画像の代わりに表示するビューを作る。
    /// - Parameter url: 画像の URL。使わない。
    /// - Returns: 画像を示すアイコン。
    func makeImage(url _: URL?) -> some View {
        Image(systemName: "photo")
            .foregroundStyle(.secondary)
    }

    /// 文中の画像の代わりに表示する画像を返す。
    /// - Parameters:
    ///   - url: 画像の URL。使わない。
    ///   - label: 画像の代替テキスト。使わない。
    /// - Returns: 画像を示すアイコン。
    func image(with _: URL, label _: String) async throws -> Image {
        Image(systemName: "photo")
    }
}
