import UIKit

enum KeyboardEngineState {
    case loading
    case ready
    case failed
}

enum KeyboardEvent {
    case letter(String, shifted: Bool)
    case text(String)
    case space
    case backspace
    case enter
    case mode
    case globe
    case retry
}

protocol KeyboardViewDelegate: AnyObject {
    func keyboard(_ keyboard: KeyboardView, didTap event: KeyboardEvent)
    func keyboard(_ keyboard: KeyboardView, didSelectCandidateAt index: Int)
    func keyboard(_ keyboard: KeyboardView, didTurnPage forward: Bool)
}

/// A self-drawn key so colour, weight and pressed state stay consistent on iOS 16.
private final class KeyButton: UIButton {
    enum Style {
        case letter
        case special
        case accent
        case mode
        case returnKey
    }

    private let normalColor: UIColor
    private let pressedColor: UIColor
    private let foreground: UIColor

    init(title: String? = nil, symbol: String? = nil, symbolSize: CGFloat = 18,
         style: Style, fontSize: CGFloat = 23, weight: UIFont.Weight = .regular,
         fixedWidth: CGFloat? = nil, fixedHeight: CGFloat? = nil) {
        switch style {
        case .letter:
            normalColor = UIColor(red: 0.19, green: 0.25, blue: 0.34, alpha: 1)
            pressedColor = UIColor(red: 0.31, green: 0.40, blue: 0.52, alpha: 1)
            foreground = .white
        case .special:
            normalColor = UIColor(red: 0.105, green: 0.15, blue: 0.22, alpha: 1)
            pressedColor = UIColor(red: 0.22, green: 0.30, blue: 0.40, alpha: 1)
            foreground = UIColor.white.withAlphaComponent(0.86)
        case .accent:
            normalColor = UIColor(red: 0.30, green: 0.86, blue: 0.75, alpha: 1)
            pressedColor = UIColor(red: 0.55, green: 0.96, blue: 0.88, alpha: 1)
            foreground = UIColor(red: 0.03, green: 0.13, blue: 0.16, alpha: 1)
        case .mode:
            normalColor = UIColor(red: 0.13, green: 0.22, blue: 0.28, alpha: 1)
            pressedColor = UIColor(red: 0.25, green: 0.43, blue: 0.48, alpha: 1)
            foreground = UIColor(red: 0.44, green: 0.92, blue: 0.82, alpha: 1)
        case .returnKey:
            normalColor = UIColor(red: 0.26, green: 0.58, blue: 0.96, alpha: 1)
            pressedColor = UIColor(red: 0.48, green: 0.73, blue: 1.0, alpha: 1)
            foreground = UIColor(red: 0.025, green: 0.08, blue: 0.15, alpha: 1)
        }

        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = 8
        layer.cornerCurve = .continuous
        clipsToBounds = true
        backgroundColor = normalColor
        setTitleColor(foreground, for: .normal)

        if let title {
            setTitle(title, for: .normal)
            titleLabel?.font = .systemFont(ofSize: fontSize, weight: weight)
            titleLabel?.adjustsFontSizeToFitWidth = true
            titleLabel?.minimumScaleFactor = 0.65
        }
        if let symbol {
            let config = UIImage.SymbolConfiguration(pointSize: symbolSize, weight: .medium)
            setImage(UIImage(systemName: symbol, withConfiguration: config), for: .normal)
            tintColor = foreground
        }
        if let fixedWidth { widthAnchor.constraint(equalToConstant: fixedWidth).isActive = true }
        if let fixedHeight { heightAnchor.constraint(equalToConstant: fixedHeight).isActive = true }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var isHighlighted: Bool {
        didSet { backgroundColor = isHighlighted ? pressedColor : normalColor }
    }

    func flashHighlight() {
        backgroundColor = pressedColor
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) { [weak self] in
            guard let self, !self.isHighlighted else { return }
            self.backgroundColor = self.normalColor
        }
    }
}

final class KeyboardView: UIView {
    weak var delegate: KeyboardViewDelegate?

    private enum Layer {
        case letters
        case numbers
        case symbols
    }

    private let candidateBar = UIView()
    private let candidateScroll = UIScrollView()
    private let candidateStack = UIStackView()
    private let keyArea = UIStackView()

    private var activeLayer: Layer = .letters
    private var shiftOn = false
    private var chinese = true
    private var engineState: KeyboardEngineState = .loading
    private var page: CandidatePage?
    private var preedit = ""
    private var statusText = ""

    override init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = UIColor(red: 0.052, green: 0.08, blue: 0.12, alpha: 1)
        buildCandidateBar()
        buildKeyArea()
        rebuildKeys()
        refreshCandidates()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func setEngineState(_ state: KeyboardEngineState, message: String = "") {
        engineState = state
        statusText = message
        refreshCandidates()
    }

    func update(page: CandidatePage?, input: String, chinese: Bool) {
        self.page = page
        self.preedit = input
        if self.chinese != chinese {
            self.chinese = chinese
            rebuildKeys()
        }
        refreshCandidates()
    }

    // MARK: Candidate strip

    private func buildCandidateBar() {
        candidateBar.translatesAutoresizingMaskIntoConstraints = false
        candidateBar.backgroundColor = UIColor(red: 0.047, green: 0.074, blue: 0.116, alpha: 1)
        addSubview(candidateBar)

        candidateScroll.translatesAutoresizingMaskIntoConstraints = false
        candidateScroll.showsHorizontalScrollIndicator = false
        candidateScroll.alwaysBounceHorizontal = true
        candidateScroll.contentInset = UIEdgeInsets(top: 0, left: 2, bottom: 0, right: 2)
        candidateBar.addSubview(candidateScroll)

        candidateStack.translatesAutoresizingMaskIntoConstraints = false
        candidateStack.axis = .horizontal
        candidateStack.alignment = .center
        candidateStack.spacing = 6
        candidateScroll.addSubview(candidateStack)

        NSLayoutConstraint.activate([
            candidateBar.topAnchor.constraint(equalTo: topAnchor),
            candidateBar.leadingAnchor.constraint(equalTo: leadingAnchor),
            candidateBar.trailingAnchor.constraint(equalTo: trailingAnchor),
            candidateBar.heightAnchor.constraint(equalToConstant: 54),

            candidateScroll.topAnchor.constraint(equalTo: candidateBar.topAnchor),
            candidateScroll.leadingAnchor.constraint(equalTo: candidateBar.leadingAnchor),
            candidateScroll.trailingAnchor.constraint(equalTo: candidateBar.trailingAnchor),
            candidateScroll.bottomAnchor.constraint(equalTo: candidateBar.bottomAnchor),

            candidateStack.topAnchor.constraint(equalTo: candidateScroll.contentLayoutGuide.topAnchor),
            candidateStack.leadingAnchor.constraint(equalTo: candidateScroll.contentLayoutGuide.leadingAnchor),
            candidateStack.trailingAnchor.constraint(equalTo: candidateScroll.contentLayoutGuide.trailingAnchor),
            candidateStack.bottomAnchor.constraint(equalTo: candidateScroll.contentLayoutGuide.bottomAnchor),
            candidateStack.heightAnchor.constraint(equalTo: candidateScroll.frameLayoutGuide.heightAnchor)
        ])

        let hairline = UIView()
        hairline.translatesAutoresizingMaskIntoConstraints = false
        hairline.backgroundColor = UIColor.white.withAlphaComponent(0.07)
        addSubview(hairline)
        NSLayoutConstraint.activate([
            hairline.topAnchor.constraint(equalTo: candidateBar.bottomAnchor),
            hairline.leadingAnchor.constraint(equalTo: leadingAnchor),
            hairline.trailingAnchor.constraint(equalTo: trailingAnchor),
            hairline.heightAnchor.constraint(equalToConstant: 1)
        ])
    }

    private func makePill(_ text: String, color: UIColor) -> UILabel {
        let container = PaddingLabel()
        container.text = text
        container.font = .systemFont(ofSize: 15, weight: .medium)
        container.textColor = color
        container.backgroundColor = color.withAlphaComponent(0.10)
        container.layer.cornerRadius = 9
        container.clipsToBounds = true
        container.contentInsets = UIEdgeInsets(top: 5, left: 10, bottom: 5, right: 10)
        container.translatesAutoresizingMaskIntoConstraints = false
        container.setContentCompressionResistancePriority(.required, for: .horizontal)
        return container
    }

    private func makeCandidateButton(_ index: Int, _ text: String, comment: String, cursor: Bool) {
        let button = UIButton(type: .custom)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.layer.cornerRadius = 10
        button.layer.cornerCurve = .continuous
        button.backgroundColor = cursor
            ? UIColor(red: 0.30, green: 0.86, blue: 0.75, alpha: 0.18)
            : UIColor.white.withAlphaComponent(0.035)
        if cursor {
            button.layer.borderWidth = 1
            button.layer.borderColor = UIColor(red: 0.30, green: 0.86, blue: 0.75, alpha: 0.42).cgColor
        }
        let title = NSMutableAttributedString(
            string: "\(index + 1) ",
            attributes: [
                .font: UIFont.systemFont(ofSize: 11, weight: .semibold),
                .foregroundColor: UIColor(red: 0.30, green: 0.86, blue: 0.75, alpha: 0.92)
            ]
        )
        title.append(NSAttributedString(
            string: text,
            attributes: [.font: UIFont.systemFont(ofSize: 21, weight: .regular), .foregroundColor: UIColor.white]
        ))
        if !comment.isEmpty {
            title.append(NSAttributedString(
                string: "  \(comment)",
                attributes: [.font: UIFont.systemFont(ofSize: 11), .foregroundColor: UIColor.white.withAlphaComponent(0.45)]
            ))
        }
        button.setAttributedTitle(title, for: .normal)
        button.contentEdgeInsets = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12)
        button.heightAnchor.constraint(equalToConstant: 40).isActive = true
        button.setContentCompressionResistancePriority(.required, for: .horizontal)
        button.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.delegate?.keyboard(self, didSelectCandidateAt: index)
        }, for: .touchUpInside)
        candidateStack.addArrangedSubview(button)
    }

    private func addPageArrow(_ forward: Bool) {
        let symbol = forward ? "chevron.right" : "chevron.left"
        let button = UIButton(type: .custom)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.setImage(UIImage(systemName: symbol, withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .bold)), for: .normal)
        button.tintColor = .white.withAlphaComponent(0.72)
        button.backgroundColor = .white.withAlphaComponent(0.06)
        button.layer.cornerRadius = 9
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: 34),
            button.heightAnchor.constraint(equalToConstant: 40)
        ])
        button.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.delegate?.keyboard(self, didTurnPage: forward)
        }, for: .touchUpInside)
        candidateStack.addArrangedSubview(button)
    }

    private func refreshCandidates() {
        candidateStack.arrangedSubviews.forEach { view in
            candidateStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        candidateScroll.setContentOffset(.zero, animated: false)

        if !preedit.isEmpty {
            candidateStack.addArrangedSubview(makePill(preedit, color: UIColor(red: 0.42, green: 0.90, blue: 0.82, alpha: 1)))
        }

        if let page {
            if let aux = page.aux, !aux.isEmpty {
                candidateStack.addArrangedSubview(makePill(aux, color: UIColor(red: 1.0, green: 0.80, blue: 0.50, alpha: 1)))
            }
            if page.hasPrev { addPageArrow(false) }
            for (index, text) in page.texts.enumerated() {
                let isCursor = index == page.cursor
                makeCandidateButton(index, text, comment: index < page.comments.count ? page.comments[index] : "", cursor: isCursor)
            }
            if page.hasNext { addPageArrow(true) }
        }

        if candidateStack.arrangedSubviews.isEmpty {
            switch engineState {
            case .loading:
                candidateStack.addArrangedSubview(makePill("正在加载离线词库…", color: UIColor.white.withAlphaComponent(0.62)))
            case .failed:
                let retry = makePill(statusText.isEmpty ? "词库加载失败 · 点此重试" : "\(statusText) · 点此重试", color: UIColor(red: 1.0, green: 0.66, blue: 0.55, alpha: 1))
                let tap = UITapGestureRecognizer(target: self, action: #selector(retryTapped))
                retry.isUserInteractionEnabled = true
                retry.addGestureRecognizer(tap)
                candidateStack.addArrangedSubview(retry)
            case .ready:
                candidateStack.addArrangedSubview(makePill(chinese ? "拼音输入 · 轻点候选上屏" : "English", color: UIColor.white.withAlphaComponent(0.44)))
            }
        }
    }

    @objc private func retryTapped() {
        delegate?.keyboard(self, didTap: .retry)
    }

    // MARK: Keys

    private func buildKeyArea() {
        keyArea.translatesAutoresizingMaskIntoConstraints = false
        keyArea.axis = .vertical
        keyArea.spacing = 7
        keyArea.distribution = .fill
        addSubview(keyArea)
        NSLayoutConstraint.activate([
            keyArea.topAnchor.constraint(equalTo: candidateBar.bottomAnchor, constant: 8),
            keyArea.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 5),
            keyArea.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -5),
            keyArea.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8)
        ])
    }

    private func addKey(_ title: String, to row: UIStackView, style: KeyButton.Style = .letter,
                        fontSize: CGFloat = 23, weight: UIFont.Weight = .regular, action: @escaping () -> Void) {
        let button = KeyButton(title: title, style: style, fontSize: fontSize, weight: weight)
        button.addAction(UIAction { _ in action() }, for: .touchUpInside)
        row.addArrangedSubview(button)
    }

    private func rebuildKeys() {
        keyArea.arrangedSubviews.forEach { view in
            keyArea.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        switch activeLayer {
        case .letters: buildLetterRows()
        case .numbers: buildNumberRows()
        case .symbols: buildSymbolRows()
        }
        keyArea.addArrangedSubview(buildBottomRow())
    }

    private func makeRow(height: CGFloat = 46) -> UIStackView {
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 5
        row.distribution = .fillEqually
        row.translatesAutoresizingMaskIntoConstraints = false
        row.heightAnchor.constraint(equalToConstant: height).isActive = true
        return row
    }

    private func buildLetterRows() {
        let chars = ["qwertyuiop", "asdfghjkl", "zxcvbnm"]
        for (rowIndex, chars) in chars.enumerated() {
            let row = makeRow()
            if rowIndex == 2 {
                let shift = KeyButton(symbol: shiftOn ? "shift.fill" : "shift", symbolSize: 18, style: shiftOn ? .accent : .special)
                shift.addAction(UIAction { [weak self] _ in
                    guard let self else { return }
                    self.shiftOn.toggle()
                    self.rebuildKeys()
                }, for: .touchUpInside)
                row.addArrangedSubview(shift)
            }
            for lower in chars.map(String.init) {
                let title = shiftOn ? lower.uppercased() : lower
                addKey(title, to: row) { [weak self] in
                    guard let self else { return }
                    let shifted = self.shiftOn
                    self.delegate?.keyboard(self, didTap: .letter(lower, shifted: shifted))
                    if shifted {
                        self.shiftOn = false
                        self.rebuildKeys()
                    }
                }
            }
            if rowIndex == 2 {
                let delete = KeyButton(symbol: "delete.left.fill", symbolSize: 19, style: .special)
                delete.addAction(UIAction { [weak self] _ in
                    guard let self else { return }
                    self.delegate?.keyboard(self, didTap: .backspace)
                }, for: .touchUpInside)
                row.addArrangedSubview(delete)
            }
            keyArea.addArrangedSubview(row)
        }
    }

    private func buildNumberRows() {
        let rows = [Array("1234567890").map(String.init), ["-", "/", ":", ";", "(", ")", "¥", "&", "@", "\""]]
        for (rowIndex, chars) in rows.enumerated() {
            let row = makeRow()
            for char in chars {
                addKey(char, to: row, fontSize: 21) { [weak self] in
                    guard let self else { return }
                    self.delegate?.keyboard(self, didTap: .text(char))
                }
            }
            keyArea.addArrangedSubview(row)
        }
        let row = makeRow()
        addKey("符号", to: row, style: .special, fontSize: 15, weight: .medium) { [weak self] in
            guard let self else { return }
            self.activeLayer = .symbols
            self.rebuildKeys()
        }
        for char in ["。", "，", "、", "？", "！", "…", "~"] {
            addKey(char, to: row, style: .letter, fontSize: 21) { [weak self] in
                guard let self else { return }
                self.delegate?.keyboard(self, didTap: .text(char))
            }
        }
        let delete = KeyButton(symbol: "delete.left.fill", symbolSize: 19, style: .special)
        delete.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.delegate?.keyboard(self, didTap: .backspace)
        }, for: .touchUpInside)
        row.addArrangedSubview(delete)
        keyArea.addArrangedSubview(row)
    }

    private func buildSymbolRows() {
        let rows = [["[", "]", "{", "}", "#", "%", "^", "*", "+", "="], ["_", "\\", "|", "~", "<", ">", "€", "£", "¥", "·"]]
        for chars in rows {
            let row = makeRow()
            for char in chars {
                addKey(char, to: row, fontSize: 21) { [weak self] in
                    guard let self else { return }
                    self.delegate?.keyboard(self, didTap: .text(char))
                }
            }
            keyArea.addArrangedSubview(row)
        }
        let row = makeRow()
        addKey("123", to: row, style: .special, fontSize: 16, weight: .medium) { [weak self] in
            guard let self else { return }
            self.activeLayer = .numbers
            self.rebuildKeys()
        }
        for char in ["。", "，", "、", "？", "！", "…", "~"] {
            addKey(char, to: row, style: .letter, fontSize: 21) { [weak self] in
                guard let self else { return }
                self.delegate?.keyboard(self, didTap: .text(char))
            }
        }
        let delete = KeyButton(symbol: "delete.left.fill", symbolSize: 19, style: .special)
        delete.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.delegate?.keyboard(self, didTap: .backspace)
        }, for: .touchUpInside)
        row.addArrangedSubview(delete)
        keyArea.addArrangedSubview(row)
    }

    private func buildBottomRow() -> UIStackView {
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 5
        row.distribution = .fill
        row.translatesAutoresizingMaskIntoConstraints = false
        row.heightAnchor.constraint(equalToConstant: 48).isActive = true

        let globe = KeyButton(symbol: "globe", symbolSize: 21, style: .special, fixedWidth: 38)
        globe.accessibilityLabel = "切换输入法"
        globe.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.delegate?.keyboard(self, didTap: .globe)
        }, for: .touchUpInside)
        row.addArrangedSubview(globe)

        let layerTitle = activeLayer == .letters ? "123" : "ABC"
        let layerButton = KeyButton(title: layerTitle, style: .special, fontSize: 15, weight: .semibold, fixedWidth: 48)
        layerButton.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.activeLayer = self.activeLayer == .letters ? .numbers : .letters
            self.shiftOn = false
            self.rebuildKeys()
        }, for: .touchUpInside)
        row.addArrangedSubview(layerButton)

        let comma = KeyButton(title: chinese ? "，" : ",", style: .special, fontSize: 22, fixedWidth: 38)
        comma.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.delegate?.keyboard(self, didTap: .text(","))
        }, for: .touchUpInside)
        row.addArrangedSubview(comma)

        let space = KeyButton(title: chinese ? "空格" : "space", style: .letter, fontSize: 16, weight: .medium)
        space.setContentHuggingPriority(.defaultLow, for: .horizontal)
        space.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        space.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.delegate?.keyboard(self, didTap: .space)
        }, for: .touchUpInside)
        row.addArrangedSubview(space)

        let period = KeyButton(title: chinese ? "。" : ".", style: .special, fontSize: 22, fixedWidth: 38)
        period.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.delegate?.keyboard(self, didTap: .text("."))
        }, for: .touchUpInside)
        row.addArrangedSubview(period)

        let mode = KeyButton(title: chinese ? "中" : "英", style: .mode, fontSize: 18, weight: .semibold, fixedWidth: 46)
        mode.accessibilityLabel = "切换中英文"
        mode.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.delegate?.keyboard(self, didTap: .mode)
        }, for: .touchUpInside)
        row.addArrangedSubview(mode)

        let enter = KeyButton(title: chinese ? "换行" : "return", style: .returnKey, fontSize: 15, weight: .semibold, fixedWidth: 58)
        enter.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.delegate?.keyboard(self, didTap: .enter)
        }, for: .touchUpInside)
        row.addArrangedSubview(enter)
        return row
    }
}

/// UILabel with comfortable tappable / readable insets.
private final class PaddingLabel: UILabel {
    var contentInsets: UIEdgeInsets = .zero

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: contentInsets))
    }

    override var intrinsicContentSize: CGSize {
        let base = super.intrinsicContentSize
        return CGSize(width: base.width + contentInsets.left + contentInsets.right,
                      height: base.height + contentInsets.top + contentInsets.bottom)
    }
}
