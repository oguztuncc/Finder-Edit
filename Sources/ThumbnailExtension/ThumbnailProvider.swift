import AppKit
import QuickLookThumbnailing
import VLCBridge

final class ThumbnailProvider: QLThumbnailProvider {
    override func provideThumbnail(for request: QLFileThumbnailRequest, _ handler: @escaping (QLThumbnailReply?, Error?) -> Void) {
        let size = request.maximumSize
        let fallbackReply = QLThumbnailReply(contextSize: size) { context in
            let bounds = CGRect(origin: .zero, size: size)
            context.setFillColor(CGColor(gray: 0.16, alpha: 1))
            context.fill(bounds)
            let inset = min(size.width, size.height) * 0.18
            let film = bounds.insetBy(dx: inset, dy: inset)
            context.setStrokeColor(CGColor(gray: 0.78, alpha: 1))
            context.setLineWidth(max(2, min(size.width, size.height) * 0.035))
            context.stroke(film)
            context.setFillColor(CGColor(gray: 0.9, alpha: 1))
            context.move(to: CGPoint(x: film.midX - film.width * 0.12, y: film.minY + film.height * 0.22))
            context.addLine(to: CGPoint(x: film.midX - film.width * 0.12, y: film.maxY - film.height * 0.22))
            context.addLine(to: CGPoint(x: film.midX + film.width * 0.22, y: film.midY))
            context.closePath()
            context.fillPath()
            return true
        }
        fallbackReply.extensionBadge = request.fileURL.pathExtension.uppercased()

        let gate = NSLock()
        var completed = false
        func finish(_ reply: QLThumbnailReply?, _ error: Error?) {
            gate.lock()
            guard !completed else {
                gate.unlock()
                return
            }
            completed = true
            gate.unlock()
            handler(reply, error)
        }

        // Bazı eski AVI kapsayıcıları libVLC'nin vout başlatmasını Quick Look
        // süresinin ötesine taşıyabiliyor; Finder'ı bekletmeden güvenli simgeyi ver.
        if request.fileURL.pathExtension.lowercased() == "avi" {
            finish(fallbackReply, nil)
            return
        }

        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 4.0) {
            finish(fallbackReply, nil)
        }

        BLVLCThumbnailer.thumbnail(for: request.fileURL, maxSize: size) { image, error in
            guard let image else {
                _ = error
                finish(fallbackReply, nil)
                return
            }
            let temporaryURL = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension("png")
            guard
                let tiff = image.tiffRepresentation,
                let bitmap = NSBitmapImageRep(data: tiff),
                let png = bitmap.representation(using: .png, properties: [:])
            else {
                finish(nil, NSError(domain: "BuyukListe.Thumbnail", code: 4, userInfo: [NSLocalizedDescriptionKey: "Küçük resim dönüştürülemedi."]))
                return
            }
            do {
                try png.write(to: temporaryURL, options: .atomic)
                finish(QLThumbnailReply(imageFileURL: temporaryURL), nil)
            } catch {
                finish(nil, error)
            }
        }
    }
}
