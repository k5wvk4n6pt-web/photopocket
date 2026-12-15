import Foundation
import Photos
import CoreImage
import UIKit

/// 写真アプリの写真を、写真アプリの「編集」として右に90度回転する
/// （写真アプリの「編集」→「元に戻す」で、いつでも元の向きに戻せる）
enum PhotoRotate {
    enum RotateError: LocalizedError {
        case notFound, failed
        var errorDescription: String? {
            switch self {
            case .notFound: return "写真アプリでこの写真が見つかりませんでした。"
            case .failed: return "回転できませんでした。もう一度お試しください。"
            }
        }
    }

    static func rotateRight(_ item: PhotoItem) async throws {
        guard let asset = PhotoAssets.asset(for: item) else { throw RotateError.notFound }

        // 今の見た目（前の編集を含む）を受け取る
        let input: PHContentEditingInput = try await withCheckedThrowingContinuation { cont in
            let options = PHContentEditingInputRequestOptions()
            options.isNetworkAccessAllowed = true
            options.canHandleAdjustmentData = { _ in false }
            asset.requestContentEditingInput(with: options) { input, _ in
                if let input { cont.resume(returning: input) } else { cont.resume(throwing: RotateError.failed) }
            }
        }
        guard let url = input.fullSizeImageURL else { throw RotateError.failed }

        let output = PHContentEditingOutput(contentEditingInput: input)
        output.adjustmentData = PHAdjustmentData(
            formatIdentifier: "com.k5wvk4n6pt.photopocket.rotate",
            formatVersion: "1",
            data: Data("rotate-right-90".utf8))
        let target = output.renderedContentURL

        let ok = await Task.detached(priority: .userInitiated) { () -> Bool in
            guard let image = CIImage(contentsOf: url, options: [.applyOrientationProperty: true]) else { return false }
            let rotated = image.oriented(.right)
            let space = image.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!
            do {
                try CIContext().writeJPEGRepresentation(
                    of: rotated, to: target, colorSpace: space,
                    options: [kCGImageDestinationLossyCompressionQuality as CIImageRepresentationOption: 0.92])
                return true
            } catch {
                return false
            }
        }.value
        guard ok else { throw RotateError.failed }

        // ここでiPhoneの「変更を許可しますか？」の確認が出る
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest(for: asset).contentEditingOutput = output
        }
    }
}
