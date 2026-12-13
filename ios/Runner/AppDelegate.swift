import Flutter
import UIKit
import UniformTypeIdentifiers
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate,
  UIDocumentPickerDelegate, UIAdaptivePresentationControllerDelegate {
  private static let maxFileBytes = 10 * 1024 * 1024
  private let fileQueue = DispatchQueue(label: "xingzhi.data", qos: .userInitiated)
  private var systemChannel: FlutterMethodChannel?
  private var dataChannel: FlutterMethodChannel?
  private var pendingFile: FileOperation?

  private final class FileOperation {
    let result: FlutterResult
    let exporting: Bool
    var exportDirectory: URL?
    var filename: String?
    var picker: UIDocumentPickerViewController?
    var processing = false
    var finished = false

    init(result: @escaping FlutterResult, exporting: Bool) {
      self.result = result
      self.exporting = exporting
    }
  }

  private struct FileFailure: Error {
    let code: String
    let message: String
  }

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let messenger = engineBridge.applicationRegistrar.messenger()
    systemChannel = FlutterMethodChannel(name: "xingzhi/system", binaryMessenger: messenger)
    systemChannel?.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "getTimeZone":
        result(TimeZone.current.identifier)
      case "openNotificationSettings":
        guard let self = self else {
          result(FlutterError(code: "settings_unavailable", message: "无法打开通知设置", details: nil))
          return
        }
        self.openNotificationSettings(result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    dataChannel = FlutterMethodChannel(name: "xingzhi/data", binaryMessenger: messenger)
    dataChannel?.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(FlutterError(code: "picker_unavailable", message: "文件选择器不可用", details: nil))
        return
      }
      self.handleDataCall(call, result: result)
    }
  }

  private func openNotificationSettings(_ result: @escaping FlutterResult) {
    let appURL = URL(string: UIApplication.openSettingsURLString)!
    let url: URL
    if #available(iOS 16.0, *) {
      url = URL(string: UIApplication.openNotificationSettingsURLString) ?? appURL
    } else {
      url = appURL
    }
    UIApplication.shared.open(url, options: [:]) { opened in
      if opened {
        result(true)
      } else if url != appURL {
        UIApplication.shared.open(appURL, options: [:]) { fallbackOpened in
          if fallbackOpened { result(true) }
          else {
            result(FlutterError(code: "settings_unavailable", message: "无法打开通知设置", details: nil))
          }
        }
      } else {
        result(FlutterError(code: "settings_unavailable", message: "无法打开通知设置", details: nil))
      }
    }
  }

  private func handleDataCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "saveText" || call.method == "pickText" else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard pendingFile == nil else {
      result(FlutterError(code: "busy", message: "请先完成当前文件操作", details: nil))
      return
    }
    if call.method == "pickText" {
      let operation = FileOperation(result: result, exporting: false)
      pendingFile = operation
      let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.data], asCopy: false)
      presentPicker(picker, operation: operation)
      return
    }
    guard let arguments = call.arguments as? [String: Any],
      let rawName = arguments["filename"] as? String,
      let content = arguments["content"] as? String,
      let mime = arguments["mimeType"] as? String else {
      result(FlutterError(code: "invalid_arguments", message: "文件参数无效", details: nil))
      return
    }
    let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
    let validMime = mime.range(of: "^[\\w!#$&^.+-]+/[\\w!#$&^.+-]+$", options: .regularExpression)
      == (mime.startIndex..<mime.endIndex)
    guard !name.isEmpty, name != ".", name != "..",
      !name.unicodeScalars.contains(where: {
        $0.value < 32 || $0.value == 127 || $0 == "/" || $0 == "\\"
      }),
      validMime else {
      result(FlutterError(code: "invalid_arguments", message: "文件名或 MIME 类型无效", details: nil))
      return
    }
    guard content.utf8.count <= Self.maxFileBytes else {
      result(FlutterError(code: "file_too_large", message: "文件不能超过 10 MiB", details: nil))
      return
    }
    let operation = FileOperation(result: result, exporting: true)
    operation.filename = name
    pendingFile = operation
    fileQueue.async {
      let directory = FileManager.default.temporaryDirectory
        .appendingPathComponent("xingzhi-export-\(UUID().uuidString)", isDirectory: true)
      do {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent(name, isDirectory: false)
        try Data(content.utf8).write(to: file, options: .atomic)
        DispatchQueue.main.async {
          operation.exportDirectory = directory
          guard self.pendingFile === operation else {
            self.removeExportDirectory(directory)
            return
          }
          let picker = UIDocumentPickerViewController(forExporting: [file], asCopy: true)
          self.presentPicker(picker, operation: operation)
        }
      } catch {
        self.removeExportDirectory(directory)
        DispatchQueue.main.async { self.finishFile(operation, error: error) }
      }
    }
  }

  private func presentPicker(_ picker: UIDocumentPickerViewController, operation: FileOperation) {
    let scene = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .first { $0.activationState == .foregroundActive }
    var presenter = scene?.windows.first(where: { $0.isKeyWindow })?.rootViewController
      ?? window?.rootViewController
    while let presented = presenter?.presentedViewController {
      presenter = presented
    }
    guard let presenter = presenter, presenter.viewIfLoaded?.window != nil,
      !presenter.isBeingDismissed, !presenter.isBeingPresented else {
      finishFile(operation, error: FileFailure(code: "picker_unavailable", message: "无法显示文件选择器"))
      return
    }
    operation.picker = picker
    picker.delegate = self
    picker.allowsMultipleSelection = false
    presenter.present(picker, animated: true) {
      picker.presentationController?.delegate = self
    }
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    guard let operation = pendingFile, operation.picker === controller, !operation.processing else { return }
    finishFile(operation)
  }

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    guard let operation = pendingFile,
      operation.picker === presentationController.presentedViewController,
      !operation.processing else { return }
    finishFile(operation)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let operation = pendingFile, operation.picker === controller, !operation.processing else { return }
    operation.processing = true
    guard urls.count == 1, let url = urls.first else {
      finishFile(operation, error: FileFailure(code: "invalid_selection", message: "请选择一个文件"))
      return
    }
    if operation.exporting {
      finishFile(operation, value: url.lastPathComponent.isEmpty ? operation.filename : url.lastPathComponent)
      return
    }
    // Access only the URL supplied by this picker, and release its security scope
    // after bounded, coordinated reading. No permanent grants or arbitrary paths.
    fileQueue.async {
      let accessed = url.startAccessingSecurityScopedResource()
      defer { if accessed { url.stopAccessingSecurityScopedResource() } }
      var coordinationError: NSError?
      var readError: Error?
      var text: String?
      NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { selected in
        do { text = try self.readSelectedFile(selected) }
        catch { readError = error }
      }
      let error = readError ?? coordinationError
      DispatchQueue.main.async {
        if error == nil && text == nil {
          self.finishFile(operation, error: FileFailure(code: "file_io", message: "无法读取所选文件"))
        } else {
          self.finishFile(operation, value: text, error: error)
        }
      }
    }
  }

  private func readSelectedFile(_ url: URL) throws -> String {
    let values = try url.resourceValues(forKeys: [.fileSizeKey, .isDirectoryKey])
    if values.isDirectory == true {
      throw FileFailure(code: "invalid_selection", message: "请选择文本文件")
    }
    if let size = values.fileSize, size > Self.maxFileBytes {
      throw FileFailure(code: "file_too_large", message: "文件不能超过 10 MiB")
    }
    guard let stream = InputStream(url: url) else {
      throw FileFailure(code: "file_io", message: "无法打开所选文件")
    }
    stream.open()
    defer { stream.close() }
    var data = Data()
    var buffer = [UInt8](repeating: 0, count: 8192)
    while true {
      let count = stream.read(&buffer, maxLength: buffer.count)
      if count < 0 {
        throw stream.streamError ?? FileFailure(code: "file_io", message: "文件读取失败")
      }
      if count == 0 { break }
      guard data.count + count <= Self.maxFileBytes else {
        throw FileFailure(code: "file_too_large", message: "文件不能超过 10 MiB")
      }
      data.append(contentsOf: buffer.prefix(count))
    }
    guard let text = String(data: data, encoding: .utf8) else {
      throw FileFailure(code: "invalid_encoding", message: "请选择 UTF-8 文本文件")
    }
    return text.hasPrefix("\u{FEFF}") ? String(text.dropFirst()) : text
  }

  private func removeExportDirectory(_ directory: URL) {
    fileQueue.async { try? FileManager.default.removeItem(at: directory) }
  }

  // Channel results complete once, on the main thread, even if the picker sends
  // both cancellation and dismissal callbacks.
  private func finishFile(_ operation: FileOperation, value: String? = nil, error: Error? = nil) {
    guard pendingFile === operation, !operation.finished else { return }
    operation.finished = true
    pendingFile = nil
    if let directory = operation.exportDirectory { removeExportDirectory(directory) }
    if let error = error {
      let failure = error as? FileFailure
        ?? FileFailure(code: "file_io", message: "文件读写失败，请检查权限和存储空间后重试")
      operation.result(FlutterError(code: failure.code, message: failure.message, details: nil))
    } else {
      operation.result(value)
    }
  }
}
