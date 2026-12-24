import UIKit
import PhotosUI
import UniformTypeIdentifiers
import ImageIO

// Only the selected item is readable. No full-library authorization.
private final class BackgroundPicker: NSObject, PHPickerViewControllerDelegate, UIDocumentPickerDelegate {
    static let shared = BackgroundPicker()
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("GenshinInstPicker", isDirectory: true)
    var changes: DispatchSourceFileSystemObject?

    func watch() {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            for name in [".score-request", ".photo-request"] {
                try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
            }
        } catch { return }
        NotificationCenter.default.addObserver(self, selector: #selector(keyboard(_:)), name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboard(_:)), name: UIResponder.keyboardWillHideNotification, object: nil)
        try? Data("0".utf8).write(to: folder.appendingPathComponent(".keyboard-ratio"))
        let fd = open(folder.path, O_EVTONLY)
        guard fd >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: .main)
        source.setCancelHandler { close(fd) }
        source.setEventHandler { [weak self] in self?.checkRequest() }
        changes = source
        source.resume()
        // Publish the exact sandbox path only after the watcher is live.
        setenv("GENSHININST_PICKER_DIR", folder.path, 1)
    }

    var window: UIWindow? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }.first(where: { $0.isKeyWindow })
    }

    var presenter: UIViewController? {
        guard var host = window?.rootViewController else { return nil }
        while let sheet = host.presentedViewController { host = sheet }
        guard host.viewIfLoaded?.window != nil, !host.isBeingDismissed else { return nil }
        host.view.endEditing(true)
        return host
    }

    @objc func keyboard(_ note: Notification) {
        var ratio: CGFloat = 0
        if note.name != UIResponder.keyboardWillHideNotification, let w = window,
           let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect {
            let overlap = w.bounds.intersection(w.convert(frame, from: w.screen.coordinateSpace))
            if !overlap.isNull && overlap.maxY >= w.bounds.maxY - 1 && overlap.width > w.bounds.width * 0.6 {
                ratio = overlap.height / max(1, w.bounds.height)
            }
        }
        try? Data(String(Double(ratio)).utf8).write(to: folder.appendingPathComponent(".keyboard-ratio"), options: .atomic)
    }

    func scoreResult(_ suffix: String, _ data: Data = Data()) {
        do { try data.write(to: folder.appendingPathComponent(".picked-score" + suffix), options: .atomic) }
        catch { if suffix != ".error" { scoreResult(".error") } }
    }

    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        scoreResult(".cancel")
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first else { scoreResult(".cancel"); return }
        DispatchQueue.global(qos: .userInitiated).async {
            defer { try? FileManager.default.removeItem(at: url) }
            let ext = url.pathExtension.lowercased()
            guard ["mid","midi","txt","json"].contains(ext), let file = try? FileHandle(forReadingFrom: url)
            else { self.scoreResult(".error"); return }
            defer { try? file.close() }
            guard let bytes = try? file.read(upToCount: 1048577), bytes.count <= 1048576 else {
                self.scoreResult(".error"); return
            }
            self.scoreResult("." + ext, bytes)
        }
    }

    func checkRequest() {
        let score = folder.appendingPathComponent(".score-request")
        if (try? FileManager.default.removeItem(at: score)) != nil {
            guard let host = presenter else { scoreResult(".unavailable"); return }
            let chooser = UIDocumentPickerViewController(forOpeningContentTypes: [.plainText, .json, .midi], asCopy: true)
            chooser.delegate = self
            host.present(chooser, animated: true)
            return
        }
        let request = folder.appendingPathComponent(".photo-request")
        do { try FileManager.default.removeItem(at: request) } catch { return }
        guard let host = presenter else { finish(".unavailable"); return }
        var config = PHPickerConfiguration()
        config.filter = .images
        config.selectionLimit = 1
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = self
        host.present(picker, animated: true)
    }

    func finish(_ suffix: String, _ data: Data = Data()) {
        let output = folder.appendingPathComponent("picked-background.png" + suffix)
        do { try data.write(to: output, options: .atomic) }
        catch { if suffix.isEmpty { finish(".error") } }
    }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true)
        guard let item = results.first?.itemProvider else { finish(".cancel"); return }
        item.loadFileRepresentation(forTypeIdentifier: "public.image") { url, _ in
            let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceThumbnailMaxPixelSize: 2560]
            guard let file = url, let src = CGImageSourceCreateWithURL(file as CFURL, nil),
                  let image = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary),
                  let bytes = UIImage(cgImage: image).pngData()
            else { self.finish(".error"); return }
            self.finish("", bytes)
        }
    }
}

@_cdecl("start_background_picker")
public func startBackgroundPicker() {
    DispatchQueue.main.async { BackgroundPicker.shared.watch() }
}
