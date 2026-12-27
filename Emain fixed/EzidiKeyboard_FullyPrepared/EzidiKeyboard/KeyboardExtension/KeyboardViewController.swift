import UIKit

private final class Key: UIButton {
    var choices: [String] = []
}

final class KeyboardViewController: UIInputViewController {
    private enum Board { case letters, numbers, symbols, emoji }
    private var board = Board.letters
    private var data: [String: Any] = [:]
    private let root = UIStackView()
    private var overlay: UIView?
    private var heightRule: NSLayoutConstraint?
    private var deleteTimer: Timer?
    private var lastTap: (id: String, time: Date)?
    private var lastWasComma = false
    private var category = 1
    private var recents: [String] = UserDefaults.standard.stringArray(forKey: "recents") ?? []

    private let emoji: [[String]] = [
        [],
        "😀 😃 😄 😁 😆 😅 😂 🤣 🥲 😊 😇 🙂 🙃 😉 😍 🥰 😘 😋 😎 🤩 🥳 😭 😡 🤔 🤗 ❤️ 💔 🔥 ✨ 🎉 🌹 🌞".components(separatedBy: " "),
        "👋 🤚 🖐️ ✋ 👌 🤌 ✌️ 🤞 🤟 🤘 🤙 👈 👉 👆 👇 ✊ 👊 👏 🙌 🤝 💪 🙏 👍 👎".components(separatedBy: " "),
        "🐶 🐱 🐭 🐹 🐰 🦊 🐻 🐼 🐨 🐯 🦁 🐮 🐷 🐸 🐵 🦄 🐔 🦅 🦉 🦋 🐢 🐬".components(separatedBy: " "),
        "🍏 🍎 🍐 🍊 🍋 🍌 🍉 🍇 🍓 🫐 🍒 🍑 🥭 🍍 🥥 🥝 🍅 🥑 🥦 🥕 🌽 🍞 🧀 🍕 🍔 🍟".components(separatedBy: " ")
    ]
    // US English secondary symbols, by key position.
    private let secondary: [[String]] = [
        ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-"],
        ["@", "#", "$", "&", "*", "(", ")", "'", "\"", "%", "_"],
        ["+", "=", "/", ";", ":", ",", ".", "?", "!", "~"]
    ]

    override func viewDidLoad() {
        super.viewDidLoad()
        overrideUserInterfaceStyle = .light
        view.backgroundColor = UIColor(red: 0.82, green: 0.84, blue: 0.86, alpha: 1)
        if let url = Bundle(for: Self.self).url(forResource: "default-layout", withExtension: "json"),
           let bytes = try? Data(contentsOf: url),
           let object = try? JSONSerialization.jsonObject(with: bytes) as? [String: Any] {
            data = object
        }
        root.axis = .vertical
        root.spacing = 7
        root.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(root)
        let height = view.heightAnchor.constraint(equalToConstant: 270)
        height.priority = UILayoutPriority(999)
        heightRule = height
        NSLayoutConstraint.activate([
            height,
            root.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 3),
            root.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -3),
            root.topAnchor.constraint(equalTo: view.topAnchor, constant: 7),
            root.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -5)
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        build()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        heightRule?.constant = traitCollection.verticalSizeClass == .compact ? 210 : 270
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        deleteTimer?.invalidate()
    }

    private func strings(_ name: String) -> [String] { data[name] as? [String] ?? [] }
    private func table(_ name: String) -> [[String]] { data[name] as? [[String]] ?? [] }

    private func show(_ next: Board) {
        board = next
        build()
    }

    private func build() {
        overlay?.removeFromSuperview()
        deleteTimer?.invalidate()
        root.arrangedSubviews.forEach { $0.removeFromSuperview() }
        root.distribution = board == .emoji ? .fill : .fillEqually
        switch board {
        case .letters: letterBoard()
        case .numbers:
            symbolBoard([["1","2","3","4","5","6","7","8","9","0"],
                         ["-","/",":",";","(",")","$","&","@","\""],
                         [".",",","?","!","'"]], toggle: "#+=", to: .symbols)
        case .symbols:
            symbolBoard([["[","]","{","}","#","%","^","*","+","="],
                         ["_","\\","|","~","<",">","€","£","¥","•"],
                         [".",",","?","!","'"]], toggle: "123", to: .numbers)
        case .emoji: emojiBoard()
        }
    }

    private func key(_ title: String, hint: String? = nil, gray: Bool = false, action: @escaping () -> Void) -> Key {
        let button = Key(type: .system)
        button.setTitle(title, for: .normal)
        button.setTitleColor(.black, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: title.count > 2 ? 16 : 21)
        button.titleLabel?.adjustsFontSizeToFitWidth = true
        button.backgroundColor = gray ? UIColor(white: 0.7, alpha: 1) : .white
        button.layer.cornerRadius = 5
        if let hint {
            let label = UILabel()
            label.text = hint
            label.font = .systemFont(ofSize: 9)
            label.textColor = .darkGray
            label.translatesAutoresizingMaskIntoConstraints = false
            button.addSubview(label)
            NSLayoutConstraint.activate([
                label.topAnchor.constraint(equalTo: button.topAnchor, constant: 1),
                label.trailingAnchor.constraint(equalTo: button.trailingAnchor, constant: -2)
            ])
        }
        button.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return button
    }

    private func row(_ items: [UIView], equal: Bool = true) -> UIStackView {
        let stack = UIStackView(arrangedSubviews: items)
        stack.spacing = 4
        stack.distribution = equal ? .fillEqually : .fill
        return stack
    }

    private func type(_ text: String) {
        lastTap = nil
        lastWasComma = text == ","
        textDocumentProxy.insertText(text)
    }

    private func space() {
        if lastWasComma, textDocumentProxy.documentContextBeforeInput?.hasSuffix(",") == true {
            textDocumentProxy.deleteBackward()
            type(". ")
        } else {
            type(" ")
        }
    }

    private func erase() {
        lastTap = nil
        lastWasComma = false
        textDocumentProxy.deleteBackward()
    }

    // First tap types at once. A quick second tap swaps it for the shifted form, if one is mapped.
    private func tapLetter(_ base: String, shifted: String, id: String) {
        if !shifted.isEmpty, let last = lastTap, last.id == id,
           Date().timeIntervalSince(last.time) < 0.3,
           textDocumentProxy.documentContextBeforeInput?.hasSuffix(base) == true {
            for _ in 0..<base.count { textDocumentProxy.deleteBackward() }
            type(shifted)
        } else {
            type(base)
            lastTap = (id, Date())
        }
    }

    private func addHold(_ button: Key, _ choices: [String]) {
        button.choices = choices
        button.addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(hold(_:))))
    }

    @objc private func hold(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began, let button = gesture.view as? Key else { return }
        popup(button.choices)
    }

    // The popup stays inside the keyboard, because extensions cannot draw outside it.
    private func popup(_ choices: [String]) {
        overlay?.removeFromSuperview()
        let panel = UIStackView()
        panel.axis = .vertical
        panel.spacing = 6
        panel.distribution = .fillEqually
        var items: [UIView] = choices.map { choice in
            key(choice) { [weak self] in
                self?.type(choice)
                self?.overlay?.removeFromSuperview()
            }
        }
        items.append(key("✕", gray: true) { [weak self] in self?.overlay?.removeFromSuperview() })
        while items.count % 5 != 0 { items.append(UIView()) }
        for start in stride(from: 0, to: items.count, by: 5) {
            panel.addArrangedSubview(row(Array(items[start..<start + 5])))
        }
        let cover = UIView(frame: view.bounds)
        cover.backgroundColor = view.backgroundColor
        cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        panel.frame = cover.bounds.insetBy(dx: 12, dy: 12)
        panel.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        cover.addSubview(panel)
        view.addSubview(cover)
        overlay = cover
    }

    private func globe() -> Key {
        let button = key("🌐", gray: true) {}
        button.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
        return button
    }

    private func deleteKey() -> Key {
        let button = key("⌫", gray: true) { [weak self] in self?.erase() }
        button.addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(repeatDelete(_:))))
        return button
    }

    @objc private func repeatDelete(_ gesture: UILongPressGestureRecognizer) {
        if gesture.state == .began {
            deleteTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in self?.erase() }
        } else if gesture.state != .changed {
            deleteTimer?.invalidate()
        }
    }

    private func bottomRow(_ modeTitle: String, _ mode: Board) {
        var items = [key(modeTitle, gray: true) { [weak self] in self?.show(mode) }]
        if needsInputModeSwitchKey { items.append(globe()) }
        items.append(key("😊", gray: true) { [weak self] in self?.show(.emoji) })
        let marks = key("◌") { [weak self] in self?.popup(self?.strings("marks") ?? []) }
        addHold(marks, strings("marks"))
        let comma = key(",") { [weak self] in self?.type(",") }
        addHold(comma, strings("punctuation"))
        items += [marks, comma]
        let spaceKey = key("space") { [weak self] in self?.space() }
        let enter = key("return", gray: true) { [weak self] in self?.type("\n") }
        let stack = row(items + [spaceKey, enter], equal: false)
        for item in items {
            item.widthAnchor.constraint(equalTo: stack.widthAnchor, multiplier: 0.1).isActive = true
        }
        enter.widthAnchor.constraint(equalTo: stack.widthAnchor, multiplier: 0.17).isActive = true
        root.addArrangedSubview(stack)
    }

    private func letterBoard() {
        let shiftedRows = table("shiftedRows")
        for (r, letters) in table("baseRows").enumerated() {
            var keys: [UIView] = letters.enumerated().map { c, base in
                let shifted = r < shiftedRows.count && c < shiftedRows[r].count ? shiftedRows[r][c] : ""
                let symbol = r < secondary.count && c < secondary[r].count ? secondary[r][c] : nil
                let button = key(base, hint: symbol) { [weak self] in
                    self?.tapLetter(base, shifted: shifted, id: "\(r)-\(c)")
                }
                let own = shifted.isEmpty ? strings("alternatePool") : [shifted]
                addHold(button, (symbol.map { [$0] } ?? []) + own)
                return button
            }
            if r == 2 { keys.append(deleteKey()) }
            root.addArrangedSubview(row(keys))
        }
        bottomRow("123", .numbers)
    }

    private func symbolBoard(_ lines: [[String]], toggle: String, to other: Board) {
        for (index, line) in lines.enumerated() {
            var keys: [UIView] = line.map { item in key(item) { [weak self] in self?.type(item) } }
            if index == 2 {
                keys.insert(key(toggle, gray: true) { [weak self] in self?.show(other) }, at: 0)
                keys.append(deleteKey())
            }
            root.addArrangedSubview(row(keys))
        }
        bottomRow("ABC", .letters)
    }

    private func emojiBoard() {
        let list = category == 0 ? recents : emoji[category]
        let scroll = UIScrollView()
        let columns = UIStackView()
        columns.spacing = 2
        columns.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(columns)
        NSLayoutConstraint.activate([
            columns.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            columns.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            columns.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            columns.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            columns.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor)
        ])
        for start in stride(from: 0, to: list.count, by: 4) {
            let column = UIStackView()
            column.axis = .vertical
            column.distribution = .fillEqually
            for index in start..<start + 4 {
                guard index < list.count else { column.addArrangedSubview(UIView()); continue }
                let item = list[index]
                let button = key(item) { [weak self] in self?.pick(item) }
                button.backgroundColor = .clear
                button.titleLabel?.font = .systemFont(ofSize: 30)
                column.addArrangedSubview(button)
            }
            column.widthAnchor.constraint(equalToConstant: 44).isActive = true
            columns.addArrangedSubview(column)
        }
        root.addArrangedSubview(scroll)

        var bar: [UIView] = [key("ABC", gray: true) { [weak self] in self?.show(.letters) }]
        if needsInputModeSwitchKey { bar.append(globe()) }
        for (index, icon) in ["🕘", "😀", "✋", "🐶", "🍎"].enumerated() {
            bar.append(key(icon, gray: index != category) { [weak self] in
                self?.category = index
                self?.build()
            })
        }
        bar.append(deleteKey())
        let categories = row(bar)
        let actions = row([key("space") { [weak self] in self?.space() },
                           key("return", gray: true) { [weak self] in self?.type("\n") }])
        for stack in [categories, actions] {
            stack.heightAnchor.constraint(equalToConstant: 36).isActive = true
            root.addArrangedSubview(stack)
        }
    }

    private func pick(_ item: String) {
        type(item)
        recents = Array(([item] + recents.filter { $0 != item }).prefix(32))
        UserDefaults.standard.set(recents, forKey: "recents")
    }
}
