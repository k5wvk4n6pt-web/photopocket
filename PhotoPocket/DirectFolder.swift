import Foundation
import SwiftData

// 分類に、フォルダを作らずに写真を直接入れられるようにする。
// 仕組み：分類ごとに「フォルダなし」という特別なフォルダを1つ持たせる。
// （新しい項目を足さずに済むので、iCloudの保存形式を変えなくてよい）
extension PhotoFolder {
    /// 「フォルダなし」の目印（並び順にこの値を入れる）
    static let directOrder = -1_000_000
    static let directName = "フォルダなし"

    /// 分類に直接入れた写真の置き場所か
    var isDirect: Bool { sortOrder == Self.directOrder }

    /// 画面に出す名前（「フォルダなし」は分類の名前で出す）
    var displayName: String { isDirect ? (category?.name ?? name) : name }
}

extension PhotoCategory {
    /// ふつうのフォルダ（「フォルダなし」を除く）
    var visibleFolders: [PhotoFolder] { folderArray.filter { !$0.isDirect } }

    /// ふつうのフォルダを並び順で（並べ替え・編集・削除用）
    var sortedVisibleFolders: [PhotoFolder] { sortedFolders.filter { !$0.isDirect } }

    var directFolder: PhotoFolder? { folderArray.first { $0.isDirect } }

    /// 分類を消す前に：「フォルダなし」に写真があれば、ふつうのフォルダにして残す
    func prepareForDelete(in context: ModelContext) {
        guard let direct = directFolder else { return }
        if direct.photoArray.isEmpty {
            context.delete(direct)
        } else {
            direct.name = "\(name)の写真"
            direct.sortOrder = 0
        }
    }
}

enum DirectFolders {
    /// すべての分類に「フォルダなし」を用意する
    @MainActor
    static func ensureAll(in context: ModelContext) {
        guard let categories = try? context.fetch(FetchDescriptor<PhotoCategory>()) else { return }
        var changed = false
        for c in categories where c.directFolder == nil {
            context.insert(PhotoFolder(name: PhotoFolder.directName, category: c,
                                       colorName: c.colorName, sortOrder: PhotoFolder.directOrder))
            changed = true
        }
        // ほかの端末で分類が消され、「フォルダなし」だけ残ったとき
        let orphans = ((try? context.fetch(FetchDescriptor<PhotoFolder>())) ?? [])
            .filter { $0.isDirect && $0.category == nil }
        for f in orphans {
            if f.photoArray.isEmpty {
                context.delete(f)
            } else {
                f.name = "分類から外れた写真"
                f.sortOrder = 0
            }
            changed = true
        }
        if changed { try? context.save() }
    }
}
