import UIKit

/// Native iOS keyboard shell for the WowType Rust core.
///
/// The controller owns the UIKit input proxy and persistence; key handling,
/// pinyin segmentation, candidates and committed text remain in `Composer`.
final class KeyboardViewController: UIInputViewController {
    private var composer: Composer?
    private var engine: Engine?
    private var rootView: KeyboardView!
    private var candidatePage: CandidatePage?
    private var loadingEngine = false
    private var saveWorkItem: DispatchWorkItem?
    private var retryGeneration = 0

    private lazy var supportDirectory: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support", isDirectory: true)
        let directory = base.appendingPathComponent("WowType", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }()

    private var userDictPath: String { supportDirectory.appendingPathComponent("user.tsv").path }
    private var historyPath: String { supportDirectory.appendingPathComponent("history.tsv").path }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.052, green: 0.08, blue: 0.12, alpha: 1)

        let keyboard = KeyboardView()
        keyboard.delegate = self
        view.addSubview(keyboard)
        NSLayoutConstraint.activate([
            keyboard.topAnchor.constraint(equalTo: view.topAnchor),
            keyboard.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            keyboard.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            keyboard.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        let preferredHeight = view.heightAnchor.constraint(equalToConstant: 278)
        preferredHeight.priority = UILayoutPriority(999)
        preferredHeight.isActive = true
        rootView = keyboard
        loadEngine()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        saveWorkItem?.cancel()
        saveWorkItem = nil
        saveLearning(wait: true)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if composer == nil && !loadingEngine {
            loadEngine()
        }
    }

    // MARK: Offline engine

    private func loadEngine() {
        guard !loadingEngine, composer?.hasEngine != true else { return }
        loadingEngine = true
        retryGeneration += 1
        let generation = retryGeneration
        rootView?.setEngineState(.loading)

        let lexiconURL = Bundle.main.url(forResource: "lexicon", withExtension: "tsv")
        let englishURL = Bundle.main.url(forResource: "english", withExtension: "txt")
        let lexiconPath = lexiconURL?.path
        let englishPath = englishURL?.path
        let userPath = userDictPath
        let historyPath = historyPath

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var loaded: Engine?
            if let lexiconPath {
                loaded = Engine(lexicon: lexiconPath)
                if let loaded {
                    if let englishPath { _ = loaded.loadEnglish(englishPath) }
                    _ = loaded.loadUserDict(userPath)
                    _ = loaded.loadHistory(historyPath)
                }
            }
            DispatchQueue.main.async {
                guard let self, generation == self.retryGeneration else { return }
                self.loadingEngine = false
                guard let loaded else {
                    self.rootView.setEngineState(.failed, message: "词库加载失败")
                    return
                }
                self.installEngine(loaded)
            }
        }
    }

    private func installEngine(_ loaded: Engine) {
        engine = loaded
        let composer = Composer(engine: loaded, client: self)
        composer.apply(WowtypeConfig())
        composer.applyInitialMode()
        composer.onCommit = { [weak self] _ in self?.scheduleSave() }
        composer.onForget = { [weak self] in
            self?.saveWorkItem?.cancel()
            self?.saveWorkItem = nil
            self?.saveLearning()
        }
        composer.sampleClipboard = { [weak self] in self?.sampleClipboardIfAllowed() }
        self.composer = composer
        rootView.setEngineState(.ready)
        render()
    }

    private func render() {
        guard rootView != nil else { return }
        let input = composer?.isComposing == true ? (composer?.input ?? "") : ""
        rootView.update(page: candidatePage, input: input, chinese: composer?.mode != .english)
    }

    private func sampleClipboardIfAllowed() {
        guard hasFullAccess, #available(iOS 16.0, *) else { return }
        guard let string = UIPasteboard.general.string, !string.isEmpty else { return }
        let clipped = string.count > 240 ? String(string.prefix(240)) : string
        // The composer reads this process-wide history when its clipboard panel refreshes.
        ClipboardHistory.remember(clipped)
    }

    private func scheduleSave() {
        saveWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.saveLearning() }
        saveWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: work)
    }

    private func saveLearning(wait: Bool = false) {
        guard let engine else { return }
        try? FileManager.default.createDirectory(at: supportDirectory, withIntermediateDirectories: true)
        _ = engine.saveUserDictAsync(userDictPath)
        _ = engine.saveHistoryAsync(historyPath)
        if wait { _ = engine.waitSaved(timeout: 1.5) }
    }
}

// MARK: TextClient — the bridge into UIKit's document proxy

extension KeyboardViewController: TextClient {
    func insertText(_ text: String) {
        guard !text.isEmpty else { return }
        textDocumentProxy.insertText(text)
    }

    func setMarkedText(_ text: String, cursor: Int) {
        let length = text.utf16.count
        let safeCursor = max(0, min(cursor, length))
        textDocumentProxy.setMarkedText(text, selectedRange: NSRange(location: safeCursor, length: 0))
    }

    func showCandidates(_ page: CandidatePage?) {
        candidatePage = page
        if composer != nil { render() }
    }

    var previousCharacter: UInt32 {
        guard let context = textDocumentProxy.documentContextBeforeInput,
              let scalar = context.unicodeScalars.last else { return 0 }
        return scalar.value
    }

    var previousCharacterIsReliable: Bool {
        textDocumentProxy.documentContextBeforeInput != nil
    }

    var allowsTranslation: Bool { false }
}

// MARK: Keyboard events

extension KeyboardViewController: KeyboardViewDelegate {
    func keyboard(_ keyboard: KeyboardView, didTap event: KeyboardEvent) {
        switch event {
        case let .letter(lower, shifted):
            if let composer {
                // Pinyin always receives lowercase keys; English preserves an explicit on-screen Shift.
                let character = composer.mode == .english && shifted ? lower.uppercased() : lower
                if composer.handle(KeyInput.char(Character(character))) {
                    render()
                    return
                }
            }
            textDocumentProxy.insertText(shifted ? lower.uppercased() : lower)

        case let .text(value):
            if let composer, composer.handle(KeyInput.char(Character(value))) {
                render()
                return
            }
            textDocumentProxy.insertText(value)

        case .space:
            if let composer, composer.handle(KeyInput.key(0x20)) {
                render()
                return
            }
            textDocumentProxy.insertText(" ")

        case .backspace:
            if let composer, composer.handle(KeyInput.key(Keysym.backspace)) {
                render()
                return
            }
            textDocumentProxy.deleteBackward()

        case .enter:
            if let composer, composer.handle(KeyInput.key(Keysym.returnKey)) {
                render()
                return
            }
            textDocumentProxy.insertText("\n")

        case .mode:
            guard let composer else { return }
            composer.switchMode(to: composer.mode == .chinese ? .english : .chinese)
            render()

        case .globe:
            advanceToNextInputMode()

        case .retry:
            loadEngine()
        }
    }

    func keyboard(_ keyboard: KeyboardView, didSelectCandidateAt index: Int) {
        guard let composer else { return }
        composer.select(index)
        render()
    }

    func keyboard(_ keyboard: KeyboardView, didTurnPage forward: Bool) {
        guard let composer else { return }
        composer.turnPage(forward: forward)
        render()
    }
}
