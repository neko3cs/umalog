//
//  RecordDeletion.swift
//  umalog
//
//  Created by neko3cs on 2026/11/30.
//

import Foundation
import SwiftData

/// レース・出走馬・馬券の削除。削除前の内容を退避し、取り消しで関連する子の記録ごと復元できるようにする。
enum RecordDeletion {
    /// レースを出走馬・馬券・買い目ごと削除し、取り消しを登録する。保存は自動保存に任せる。
    /// - Parameters:
    ///   - race: 削除するレース。
    ///   - context: 削除と復元に使う ModelContext。
    ///   - undoManager: 取り消しを登録する UndoManager。nil なら取り消しを登録しない。
    static func deleteRace(_ race: Race, in context: ModelContext, undoManager: UndoManager?) {
        let snapshot = RaceSnapshot(from: race)
        undoManager?.registerUndo(withTarget: context) { [snapshot] ctx in
            snapshot.restore(into: ctx)
        }
        undoManager?.setActionName("レースを削除")

        (race.entries ?? []).forEach { context.delete($0) }
        for bet in race.bets ?? [] {
            (bet.selections ?? []).forEach { context.delete($0) }
            context.delete(bet)
        }
        context.delete(race)
    }

    /// 出走馬を削除し、取り消しを登録する。保存は自動保存に任せる。
    /// - Parameters:
    ///   - entry: 削除する出走馬。
    ///   - race: 出走馬の親レース。取り消しのときにこのレースへ戻す。
    ///   - context: 削除と復元に使う ModelContext。
    ///   - undoManager: 取り消しを登録する UndoManager。nil なら取り消しを登録しない。
    static func deleteEntry(_ entry: RaceEntry, of race: Race, in context: ModelContext, undoManager: UndoManager?) {
        let snapshot = EntrySnapshot(from: entry)
        let raceId = race.persistentModelID
        undoManager?.registerUndo(withTarget: context) { [snapshot, raceId] ctx in
            // `ctx.model(for:)` は削除済みのレースも返し、そこへ出走馬を戻すとクラッシュするため、保存されているレースから探す
            guard let raceRef = Self.savedRace(raceId, in: ctx) else { return }
            snapshot.restore(into: ctx, race: raceRef)
            // 取り消しで復元した出走馬は新しいレコードになる。自動保存を待つと、詳細画面に出たあとで
            // 一時 ID が恒久 ID に変わり、行が作り直されるため、表示前にここで保存する（Issue #55）
            try? ctx.save()
        }
        undoManager?.setActionName("出走馬を削除")
        context.delete(entry)
    }

    /// 馬券を買い目ごと削除し、取り消しを登録する。保存は自動保存に任せる。
    /// - Parameters:
    ///   - bet: 削除する馬券。
    ///   - race: 馬券の親レース。取り消しのときにこのレースへ戻す。
    ///   - context: 削除と復元に使う ModelContext。
    ///   - undoManager: 取り消しを登録する UndoManager。nil なら取り消しを登録しない。
    static func deleteBet(_ bet: Bet, of race: Race, in context: ModelContext, undoManager: UndoManager?) {
        let snapshot = BetSnapshot(from: bet)
        let raceId = race.persistentModelID
        undoManager?.registerUndo(withTarget: context) { [snapshot, raceId] ctx in
            guard let raceRef = Self.savedRace(raceId, in: ctx) else { return }
            let ticketTypes = (try? ctx.fetch(FetchDescriptor<TicketType>())) ?? []
            snapshot.restore(into: ctx, race: raceRef, ticketTypes: ticketTypes)
            // 取り消しで復元した馬券は新しいレコードになる。自動保存を待つと、詳細画面に出たあとで
            // 一時 ID が恒久 ID に変わり、行が作り直されるため、表示前にここで保存する（Issue #55）
            try? ctx.save()
        }
        undoManager?.setActionName("馬券を削除")
        (bet.selections ?? []).forEach { context.delete($0) }
        context.delete(bet)
    }

    /// 取り消しで出走馬・馬券を戻す先のレースを、保存されているレースから探す。
    /// - Parameters:
    ///   - id: 削除したときの親レースの永続 ID。
    ///   - context: 探す ModelContext。
    /// - Returns: 親レース。レースも削除されていれば nil。
    private static func savedRace(_ id: PersistentIdentifier, in context: ModelContext) -> Race? {
        ((try? context.fetch(FetchDescriptor<Race>())) ?? []).first { $0.persistentModelID == id }
    }
}
