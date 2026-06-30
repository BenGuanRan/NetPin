import AppKit
import Foundation
import ServiceManagement

private struct IPInfo {
    var ip: String = "获取中"
    var city: String = ""
    var region: String = ""
    var country: String = ""
    var countryCode: String = ""
    var org: String = "未知"
    var updatedAt: Date?
    var error: String?

    var fullPlace: String {
        [country, region, city]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}

private struct SpeedSample {
    var downloadBytesPerSecond: Double = 0
    var uploadBytesPerSecond: Double = 0
    var interfaceName: String = "未知"
}

private struct InterfaceBytes {
    var received: UInt64
    var sent: UInt64
    var name: String
}

private enum LocationLanguage: String, CaseIterable {
    case english
    case simplifiedChinese

    var title: String {
        switch self {
        case .english: return "English"
        case .simplifiedChinese: return "中文"
        }
    }

    var queryCode: String {
        switch self {
        case .english: return "en"
        case .simplifiedChinese: return "zh-CN"
        }
    }
}

private final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let locationLanguageKey = "locationLanguage"

    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var menu = NSMenu()
    private var ipInfo = IPInfo()
    private var speed = SpeedSample()
    private var previousBytes: InterfaceBytes?
    private var previousBytesDate: Date?
    private var speedTimer: Timer?
    private var ipTimer: Timer?
    private var isRefreshingIP = false

    private var ipMenuItem = NSMenuItem()
    private var placeMenuItem = NSMenuItem()
    private var orgMenuItem = NSMenuItem()
    private var interfaceMenuItem = NSMenuItem()
    private var updatedMenuItem = NSMenuItem()
    private var downloadMenuItem = NSMenuItem()
    private var uploadMenuItem = NSMenuItem()
    private var refreshMenuItem = NSMenuItem()
    private var launchAtLoginMenuItem = NSMenuItem()
    private var languageMenuItems: [LocationLanguage: NSMenuItem] = [:]

    private var locationLanguage: LocationLanguage {
        get {
            let rawValue = UserDefaults.standard.string(forKey: Self.locationLanguageKey) ?? LocationLanguage.english.rawValue
            return LocationLanguage(rawValue: rawValue) ?? .english
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: Self.locationLanguageKey)
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        configureStatusItem()
        configureMenu()
        refreshIP()
        sampleSpeed()

        speedTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.sampleSpeed()
        }
        ipTimer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            self?.refreshIP()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        speedTimer?.invalidate()
        ipTimer?.invalidate()
    }

    private func configureStatusItem() {
        statusItem.button?.font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        statusItem.button?.target = self
        statusItem.button?.action = #selector(openMenu)
        updateStatusTitle()
    }

    private func configureMenu() {
        menu.autoenablesItems = false

        let title = NSMenuItem(title: "NetPin", action: nil, keyEquivalent: "")
        title.isEnabled = false
        menu.addItem(title)
        menu.addItem(.separator())

        ipMenuItem = NSMenuItem(title: "公网 IP：获取中", action: #selector(copyIP), keyEquivalent: "c")
        ipMenuItem.target = self
        menu.addItem(ipMenuItem)

        placeMenuItem = NSMenuItem(title: "所在地：获取中", action: nil, keyEquivalent: "")
        placeMenuItem.isEnabled = false
        menu.addItem(placeMenuItem)

        orgMenuItem = NSMenuItem(title: "运营商：未知", action: nil, keyEquivalent: "")
        orgMenuItem.isEnabled = false
        menu.addItem(orgMenuItem)

        interfaceMenuItem = NSMenuItem(title: "网络接口：未知", action: nil, keyEquivalent: "")
        interfaceMenuItem.isEnabled = false
        menu.addItem(interfaceMenuItem)

        updatedMenuItem = NSMenuItem(title: "更新时间：尚未更新", action: nil, keyEquivalent: "")
        updatedMenuItem.isEnabled = false
        menu.addItem(updatedMenuItem)

        menu.addItem(.separator())

        downloadMenuItem = NSMenuItem(title: "下载：0 KB/s", action: nil, keyEquivalent: "")
        downloadMenuItem.isEnabled = false
        menu.addItem(downloadMenuItem)

        uploadMenuItem = NSMenuItem(title: "上传：0 KB/s", action: nil, keyEquivalent: "")
        uploadMenuItem.isEnabled = false
        menu.addItem(uploadMenuItem)

        menu.addItem(.separator())

        let languageMenu = NSMenu()
        for language in LocationLanguage.allCases {
            let item = NSMenuItem(title: language.title, action: #selector(changeLocationLanguage(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = language.rawValue
            languageMenu.addItem(item)
            languageMenuItems[language] = item
        }
        let languageRoot = NSMenuItem(title: "所在地语言", action: nil, keyEquivalent: "")
        languageRoot.submenu = languageMenu
        menu.addItem(languageRoot)

        menu.addItem(.separator())

        refreshMenuItem = NSMenuItem(title: "刷新 IP 与位置", action: #selector(refreshIPFromMenu), keyEquivalent: "r")
        refreshMenuItem.target = self
        menu.addItem(refreshMenuItem)

        launchAtLoginMenuItem = NSMenuItem(title: "开机自动启动", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        launchAtLoginMenuItem.target = self
        menu.addItem(launchAtLoginMenuItem)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "退出", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        statusItem.menu = menu
        updateMenu()
    }

    @objc private func openMenu() {
        statusItem.button?.performClick(nil)
    }

    @objc private func refreshIPFromMenu() {
        refreshIP()
    }

    @objc private func changeLocationLanguage(_ sender: NSMenuItem) {
        guard let rawValue = sender.representedObject as? String,
              let language = LocationLanguage(rawValue: rawValue) else { return }
        locationLanguage = language
        ipInfo = IPInfo()
        updateMenu()
        refreshIP()
    }

    @objc private func copyIP() {
        guard !ipInfo.ip.isEmpty, ipInfo.ip != "获取中" else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(ipInfo.ip, forType: .string)
    }

    @objc private func toggleLaunchAtLogin() {
        if #available(macOS 13.0, *) {
            do {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                } else {
                    try SMAppService.mainApp.register()
                }
            } catch {
                showAlert(title: "无法修改开机启动", message: error.localizedDescription)
            }
            updateMenu()
        }
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func refreshIP() {
        guard !isRefreshingIP else { return }
        isRefreshingIP = true
        refreshMenuItem.title = "正在刷新..."
        updateStatusTitle()

        let language = locationLanguage.queryCode
        let services = [
            URL(string: "https://ipapi.co/json/?lang=\(language)"),
            URL(string: "https://ipwho.is/?lang=\(language)"),
            URL(string: "https://ipinfo.io/json"),
            URL(string: "https://api.myip.com")
        ].compactMap { $0 }

        fetchIPInfo(from: services) { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                self.isRefreshingIP = false
                switch result {
                case .success(let info):
                    self.ipInfo = info
                case .failure(let error):
                    self.ipInfo.error = error.localizedDescription
                    if self.ipInfo.updatedAt == nil {
                        self.ipInfo.city = ""
                    }
                }
                self.refreshMenuItem.title = "刷新 IP 与位置"
                self.updateStatusTitle()
                self.updateMenu()
            }
        }
    }

    private func fetchIPInfo(from urls: [URL], completion: @escaping (Result<IPInfo, Error>) -> Void) {
        var remaining = urls

        func attemptNext(lastError: Error?) {
            guard !remaining.isEmpty else {
                completion(.failure(lastError ?? NSError(domain: "NetPin", code: -1, userInfo: [NSLocalizedDescriptionKey: "所有 IP 服务都不可用"])))
                return
            }

            let url = remaining.removeFirst()
            var request = URLRequest(url: url)
            request.timeoutInterval = 6
            request.setValue("NetPin", forHTTPHeaderField: "User-Agent")

            URLSession.shared.dataTask(with: request) { data, response, error in
                if let error {
                    attemptNext(lastError: error)
                    return
                }
                guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode), let data else {
                    attemptNext(lastError: NSError(domain: "NetPin", code: -2, userInfo: [NSLocalizedDescriptionKey: "IP 服务返回异常"]))
                    return
                }
                do {
                    completion(.success(try Self.parseIPInfo(data)))
                } catch {
                    attemptNext(lastError: error)
                }
            }.resume()
        }

        attemptNext(lastError: nil)
    }

    private static func parseIPInfo(_ data: Data) throws -> IPInfo {
        let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard let object else {
            throw NSError(domain: "NetPin", code: -3, userInfo: [NSLocalizedDescriptionKey: "无法解析 IP 信息"])
        }

        let ip = stringValue(object, keys: ["ip", "query"])
        var info = IPInfo()
        info.ip = ip.isEmpty ? "未知" : ip
        info.city = stringValue(object, keys: ["city"])
        info.region = stringValue(object, keys: ["region", "regionName"])
        let country = stringValue(object, keys: ["country_name", "country"])
        let countryCode = stringValue(object, keys: ["country_code", "countryCode", "cc"])
        if country.count == 2, country.range(of: #"^[A-Za-z]{2}$"#, options: .regularExpression) != nil {
            info.countryCode = country.uppercased()
            info.country = ""
        } else {
            info.country = country
            info.countryCode = countryCode.uppercased()
        }
        info.org = stringValue(object, keys: ["org", "isp"])
        if info.org.isEmpty {
            info.org = nestedStringValue(object, path: ["connection", "org"])
        }
        if info.org.isEmpty {
            info.org = nestedStringValue(object, path: ["connection", "isp"])
        }
        info.updatedAt = Date()
        info.error = nil

        if info.org.isEmpty {
            info.org = "未知"
        }
        return info
    }

    private static func stringValue(_ object: [String: Any], keys: [String]) -> String {
        for key in keys {
            if let value = object[key] as? String, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return value
            }
        }
        return ""
    }

    private static func nestedStringValue(_ object: [String: Any], path: [String]) -> String {
        var current: Any = object
        for key in path {
            guard let dictionary = current as? [String: Any], let value = dictionary[key] else {
                return ""
            }
            current = value
        }
        guard let value = current as? String else { return "" }
        return value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func sampleSpeed() {
        guard let bytes = readInterfaceBytes() else {
            speed = SpeedSample(downloadBytesPerSecond: 0, uploadBytesPerSecond: 0, interfaceName: "未知")
            updateStatusTitle()
            updateMenu()
            return
        }

        let now = Date()
        if let previousBytes, let previousBytesDate {
            let interval = max(now.timeIntervalSince(previousBytesDate), 0.1)
            let receivedDelta = bytes.received >= previousBytes.received ? bytes.received - previousBytes.received : 0
            let sentDelta = bytes.sent >= previousBytes.sent ? bytes.sent - previousBytes.sent : 0
            speed = SpeedSample(
                downloadBytesPerSecond: Double(receivedDelta) / interval,
                uploadBytesPerSecond: Double(sentDelta) / interval,
                interfaceName: bytes.name
            )
        } else {
            speed = SpeedSample(downloadBytesPerSecond: 0, uploadBytesPerSecond: 0, interfaceName: bytes.name)
        }

        self.previousBytes = bytes
        self.previousBytesDate = now
        updateStatusTitle()
        updateMenu()
    }

    private func readInterfaceBytes() -> InterfaceBytes? {
        var pointer: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&pointer) == 0, let first = pointer else { return nil }
        defer { freeifaddrs(first) }

        var received: UInt64 = 0
        var sent: UInt64 = 0
        var names = Set<String>()
        var cursor: UnsafeMutablePointer<ifaddrs>? = first

        while let current = cursor {
            defer { cursor = current.pointee.ifa_next }

            let flags = Int32(current.pointee.ifa_flags)
            guard flags & IFF_UP != 0, flags & IFF_LOOPBACK == 0 else { continue }
            guard let address = current.pointee.ifa_addr, address.pointee.sa_family == UInt8(AF_LINK) else { continue }
            guard let dataPointer = current.pointee.ifa_data else { continue }

            let name = String(cString: current.pointee.ifa_name)
            let data = dataPointer.assumingMemoryBound(to: if_data.self).pointee
            received += UInt64(data.ifi_ibytes)
            sent += UInt64(data.ifi_obytes)
            names.insert(name)
        }

        guard received > 0 || sent > 0 else { return nil }
        let preferred = ["en0", "en1", "bridge100"].first { names.contains($0) } ?? names.sorted().first ?? "未知"
        return InterfaceBytes(received: received, sent: sent, name: preferred)
    }

    private func updateStatusTitle() {
        let title: String
        if isRefreshingIP && ipInfo.updatedAt == nil {
            title = "更新中 · ↓0 ↑0"
        } else if ipInfo.updatedAt == nil && ipInfo.error != nil {
            title = "离线 · ↓0 ↑0"
        } else {
            title = "\(shortPlace) · ↓\(compactSpeed(speed.downloadBytesPerSecond)) ↑\(compactSpeed(speed.uploadBytesPerSecond))"
        }
        statusItem.button?.title = title
    }

    private func updateMenu() {
        ipMenuItem.title = "公网 IP：\(ipInfo.ip)"
        let fullPlace = fullPlaceText.isEmpty ? unknownLocationText : fullPlaceText
        placeMenuItem.title = "所在地：\(fullPlace)"
        orgMenuItem.title = "运营商：\(ipInfo.org)"
        interfaceMenuItem.title = "网络接口：\(speed.interfaceName)"
        updatedMenuItem.title = "更新时间：\(updatedText())"
        downloadMenuItem.title = "下载：\(fullSpeed(speed.downloadBytesPerSecond))"
        uploadMenuItem.title = "上传：\(fullSpeed(speed.uploadBytesPerSecond))"

        if #available(macOS 13.0, *) {
            launchAtLoginMenuItem.isEnabled = true
            launchAtLoginMenuItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        } else {
            launchAtLoginMenuItem.isEnabled = false
        }

        for (language, item) in languageMenuItems {
            item.state = language == locationLanguage ? .on : .off
        }
    }

    private var shortPlace: String {
        let country = localizedCountryName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !country.isEmpty {
            return country
        }

        let city = ipInfo.city.trimmingCharacters(in: .whitespacesAndNewlines)
        if !city.isEmpty {
            return city
        }

        return unknownLocationText
    }

    private var localizedCountryName: String {
        let code = ipInfo.countryCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if !code.isEmpty {
            let localeIdentifier = locationLanguage == .simplifiedChinese ? "zh_Hans" : "en_US"
            if let name = Locale(identifier: localeIdentifier).localizedString(forRegionCode: code) {
                return name
            }
        }
        return ipInfo.country
    }

    private var fullPlaceText: String {
        [localizedCountryName, ipInfo.region, ipInfo.city]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    private var unknownLocationText: String {
        locationLanguage == .simplifiedChinese ? "位置未知" : "Unknown"
    }

    private func updatedText() -> String {
        if let error = ipInfo.error, ipInfo.updatedAt == nil {
            return "失败：\(error)"
        }
        guard let updatedAt = ipInfo.updatedAt else { return "尚未更新" }
        let seconds = max(Int(Date().timeIntervalSince(updatedAt)), 0)
        if seconds < 60 { return "\(seconds) 秒前" }
        if seconds < 3600 { return "\(seconds / 60) 分钟前" }
        return "\(seconds / 3600) 小时前"
    }

    private func compactSpeed(_ bytesPerSecond: Double) -> String {
        if bytesPerSecond >= 1_000_000 {
            return String(format: "%.1f", bytesPerSecond / 1_000_000)
        }
        if bytesPerSecond >= 1_000 {
            return String(format: "%.0fK", bytesPerSecond / 1_000)
        }
        return "0"
    }

    private func fullSpeed(_ bytesPerSecond: Double) -> String {
        if bytesPerSecond >= 1_000_000 {
            return String(format: "%.1f MB/s", bytesPerSecond / 1_000_000)
        }
        if bytesPerSecond >= 1_000 {
            return String(format: "%.0f KB/s", bytesPerSecond / 1_000)
        }
        return String(format: "%.0f B/s", bytesPerSecond)
    }

    private func showAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.runModal()
    }
}

let app = NSApplication.shared
private let delegate = AppDelegate()
app.delegate = delegate
app.run()
