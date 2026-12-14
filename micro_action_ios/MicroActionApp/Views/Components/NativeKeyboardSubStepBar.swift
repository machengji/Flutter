import SwiftUI
import UIKit

/// 基于 iOS 16 原生 UIView.keyboardLayoutGuide 的丝滑子步骤输入宿主：
/// - 输入条由 Auto Layout 直接钉在系统键盘顶边（与系统键盘原生弹簧动画 120Hz 同帧升降、零跳帧、零闪烁）
/// - 不触发底层 SwiftUI `.safeAreaInset` 或 TabBar 重排抢帧，原生支持中文拼音输入法、连续回车添步与轻点外部收起
struct NativeKeyboardSubStepHost: UIViewRepresentable {
    let isPresented: Bool
    let parentTitle: String
    let onSubmit: (String) -> Void
    let onDismiss: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onSubmit: onSubmit, onDismiss: onDismiss)
    }

    func makeUIView(context: Context) -> SubStepKeyboardOverlayView {
        let view = SubStepKeyboardOverlayView()
        view.coordinator = context.coordinator
        context.coordinator.overlayView = view
        return view
    }

    func updateUIView(_ uiView: SubStepKeyboardOverlayView, context: Context) {
        context.coordinator.onSubmit = onSubmit
        context.coordinator.onDismiss = onDismiss
        uiView.configure(isPresented: isPresented, parentTitle: parentTitle)
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var onSubmit: (String) -> Void
        var onDismiss: () -> Void
        weak var overlayView: SubStepKeyboardOverlayView?

        init(onSubmit: @escaping (String) -> Void, onDismiss: @escaping () -> Void) {
            self.onSubmit = onSubmit
            self.onDismiss = onDismiss
        }

        @objc func handleTextChanged(_ textField: UITextField) {
            overlayView?.refreshActionButtonAppearance()
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            if textField.markedTextRange != nil {
                return true
            }
            overlayView?.handleReturnOrSendTap()
            return false
        }

        @objc func handleDoneTapped() {
            overlayView?.handleDoneButtonTap()
        }

        @objc func handleActionTapped() {
            overlayView?.handleReturnOrSendTap()
        }
    }
}

final class SubStepKeyboardOverlayView: UIView {
    weak var coordinator: NativeKeyboardSubStepHost.Coordinator? {
        didSet {
            textField.delegate = coordinator
            if let coordinator {
                textField.addTarget(coordinator, action: #selector(NativeKeyboardSubStepHost.Coordinator.handleTextChanged(_:)), for: .editingChanged)
                doneButton.addTarget(coordinator, action: #selector(NativeKeyboardSubStepHost.Coordinator.handleDoneTapped), for: .touchUpInside)
                actionButton.addTarget(coordinator, action: #selector(NativeKeyboardSubStepHost.Coordinator.handleActionTapped), for: .touchUpInside)
            }
        }
    }

    private var isActive: Bool = false
    private var pendingFocus: Bool = false
    private var isProgrammaticDismiss: Bool = false
    private var observers: [NSObjectProtocol] = []
    private lazy var dismissTapGesture: UITapGestureRecognizer = {
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleOutsideTap))
        tap.cancelsTouchesInView = true
        tap.delegate = self
        return tap
    }()

    private let barCard = UIView()
    private let headerIcon = UIImageView()
    private let headerLabel = UILabel()
    private let doneButton = UIButton(type: .system)
    private let inputContainer = UIView()
    private let plusIcon = UIImageView()
    private let textField = UITextField()
    private let actionButton = UIButton(type: .system)

    // 动态适配深浅双模色板
    private static let surfaceColor = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.09, green: 0.14, blue: 0.12, alpha: 0.98)
            : UIColor(red: 0.985, green: 0.978, blue: 0.955, alpha: 0.99)
    }
    private static let inputBgColor = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.13, green: 0.20, blue: 0.17, alpha: 1.0)
            : UIColor(red: 0.94, green: 0.95, blue: 0.92, alpha: 1.0)
    }
    private static let primaryColor = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.455, green: 0.776, blue: 0.616, alpha: 1.0)
            : UIColor(red: 0.176, green: 0.416, blue: 0.310, alpha: 1.0)
    }
    private static let textPrimaryColor = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.93, green: 0.95, blue: 0.93, alpha: 1.0)
            : UIColor(red: 0.12, green: 0.17, blue: 0.14, alpha: 1.0)
    }
    private static let textSecondaryColor = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.68, green: 0.75, blue: 0.71, alpha: 1.0)
            : UIColor(red: 0.40, green: 0.47, blue: 0.43, alpha: 1.0)
    }
    private static let borderColor = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor.white.withAlphaComponent(0.14)
            : UIColor(red: 0.176, green: 0.416, blue: 0.310, alpha: 0.18)
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupHierarchy()
        setupConstraints()
        registerKeyboardNotifications()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        for token in observers {
            NotificationCenter.default.removeObserver(token)
        }
    }

    private func setupHierarchy() {
        backgroundColor = .clear
        isOpaque = false
        keyboardLayoutGuide.followsUndockedKeyboard = true
        addGestureRecognizer(dismissTapGesture)

        barCard.translatesAutoresizingMaskIntoConstraints = false
        barCard.backgroundColor = Self.surfaceColor
        barCard.layer.cornerRadius = 20
        barCard.layer.cornerCurve = .continuous
        barCard.layer.borderWidth = 0.85
        barCard.layer.borderColor = Self.borderColor.cgColor
        barCard.layer.shadowColor = UIColor.black.cgColor
        barCard.layer.shadowOpacity = 0.14
        barCard.layer.shadowRadius = 16
        barCard.layer.shadowOffset = CGSize(width: 0, height: -3)
        barCard.isHidden = true
        barCard.alpha = 0
        addSubview(barCard)

        headerIcon.translatesAutoresizingMaskIntoConstraints = false
        headerIcon.image = UIImage(systemName: "arrow.turn.down.right", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .bold))
        headerIcon.tintColor = Self.primaryColor
        headerIcon.contentMode = .scaleAspectFit
        barCard.addSubview(headerIcon)

        headerLabel.translatesAutoresizingMaskIntoConstraints = false
        headerLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        headerLabel.textColor = Self.textSecondaryColor
        headerLabel.lineBreakMode = .byTruncatingTail
        barCard.addSubview(headerLabel)

        doneButton.translatesAutoresizingMaskIntoConstraints = false
        doneButton.setTitle("完成", for: .normal)
        doneButton.titleLabel?.font = .systemFont(ofSize: 12.5, weight: .bold)
        doneButton.setTitleColor(Self.primaryColor, for: .normal)
        barCard.addSubview(doneButton)

        inputContainer.translatesAutoresizingMaskIntoConstraints = false
        inputContainer.backgroundColor = Self.inputBgColor
        inputContainer.layer.cornerRadius = 13
        inputContainer.layer.cornerCurve = .continuous
        inputContainer.layer.borderWidth = 1.0
        inputContainer.layer.borderColor = Self.primaryColor.withAlphaComponent(0.28).cgColor
        barCard.addSubview(inputContainer)

        plusIcon.translatesAutoresizingMaskIntoConstraints = false
        plusIcon.image = UIImage(systemName: "plus", withConfiguration: UIImage.SymbolConfiguration(pointSize: 13, weight: .bold))
        plusIcon.tintColor = Self.primaryColor
        plusIcon.contentMode = .scaleAspectFit
        inputContainer.addSubview(plusIcon)

        textField.translatesAutoresizingMaskIntoConstraints = false
        textField.font = .systemFont(ofSize: 14)
        textField.textColor = Self.textPrimaryColor
        textField.tintColor = Self.primaryColor
        textField.attributedPlaceholder = NSAttributedString(
            string: "手写一步小动作…",
            attributes: [.foregroundColor: Self.textSecondaryColor.withAlphaComponent(0.7)]
        )
        textField.returnKeyType = .send
        textField.enablesReturnKeyAutomatically = false
        textField.clearButtonMode = .never
        inputContainer.addSubview(textField)

        actionButton.translatesAutoresizingMaskIntoConstraints = false
        inputContainer.addSubview(actionButton)

        refreshActionButtonAppearance()
    }

    private func setupConstraints() {
        let guideConstraint = barCard.bottomAnchor.constraint(equalTo: keyboardLayoutGuide.topAnchor, constant: -6)
        guideConstraint.priority = .required

        NSLayoutConstraint.activate([
            barCard.leadingAnchor.constraint(equalTo: safeAreaLayoutGuide.leadingAnchor, constant: 10),
            barCard.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor, constant: -10),
            guideConstraint,

            headerIcon.leadingAnchor.constraint(equalTo: barCard.leadingAnchor, constant: 14),
            headerIcon.centerYAnchor.constraint(equalTo: doneButton.centerYAnchor),
            headerIcon.widthAnchor.constraint(equalToConstant: 13),
            headerIcon.heightAnchor.constraint(equalToConstant: 13),

            headerLabel.leadingAnchor.constraint(equalTo: headerIcon.trailingAnchor, constant: 6),
            headerLabel.centerYAnchor.constraint(equalTo: doneButton.centerYAnchor),
            headerLabel.trailingAnchor.constraint(lessThanOrEqualTo: doneButton.leadingAnchor, constant: -8),

            doneButton.topAnchor.constraint(equalTo: barCard.topAnchor, constant: 8),
            doneButton.trailingAnchor.constraint(equalTo: barCard.trailingAnchor, constant: -14),
            doneButton.heightAnchor.constraint(equalToConstant: 26),

            inputContainer.topAnchor.constraint(equalTo: doneButton.bottomAnchor, constant: 6),
            inputContainer.leadingAnchor.constraint(equalTo: barCard.leadingAnchor, constant: 12),
            inputContainer.trailingAnchor.constraint(equalTo: barCard.trailingAnchor, constant: -12),
            inputContainer.bottomAnchor.constraint(equalTo: barCard.bottomAnchor, constant: -12),
            inputContainer.heightAnchor.constraint(equalToConstant: 42),

            plusIcon.leadingAnchor.constraint(equalTo: inputContainer.leadingAnchor, constant: 11),
            plusIcon.centerYAnchor.constraint(equalTo: inputContainer.centerYAnchor),
            plusIcon.widthAnchor.constraint(equalToConstant: 14),
            plusIcon.heightAnchor.constraint(equalToConstant: 14),

            textField.leadingAnchor.constraint(equalTo: plusIcon.trailingAnchor, constant: 8),
            textField.trailingAnchor.constraint(equalTo: actionButton.leadingAnchor, constant: -8),
            textField.topAnchor.constraint(equalTo: inputContainer.topAnchor, constant: 4),
            textField.bottomAnchor.constraint(equalTo: inputContainer.bottomAnchor, constant: -4),

            actionButton.trailingAnchor.constraint(equalTo: inputContainer.trailingAnchor, constant: -8),
            actionButton.centerYAnchor.constraint(equalTo: inputContainer.centerYAnchor),
            actionButton.widthAnchor.constraint(equalToConstant: 28),
            actionButton.heightAnchor.constraint(equalToConstant: 28)
        ])
    }

    private func registerKeyboardNotifications() {
        let willHide = NotificationCenter.default.addObserver(
            forName: UIResponder.keyboardWillHideNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self, self.isActive else { return }
            let duration = (note.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? TimeInterval) ?? 0.22
            UIView.animate(withDuration: duration, delay: 0, options: [.beginFromCurrentState, .curveEaseOut]) {
                self.barCard.alpha = 0
            }
        }
        let didHide = NotificationCenter.default.addObserver(
            forName: UIResponder.keyboardDidHideNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self, self.isActive, !self.textField.isFirstResponder else { return }
            self.finishDismiss()
        }
        observers = [willHide, didHide]
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        barCard.layer.borderColor = Self.borderColor.cgColor
        inputContainer.layer.borderColor = Self.primaryColor.withAlphaComponent(0.28).cgColor
        refreshActionButtonAppearance()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil && pendingFocus && isActive {
            pendingFocus = false
            textField.becomeFirstResponder()
        }
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard isActive, !barCard.isHidden, barCard.alpha > 0.05 else {
            return nil
        }
        let converted = convert(point, to: barCard)
        if barCard.bounds.contains(converted) {
            return super.hitTest(point, with: event)
        }
        return self
    }

    @objc private func handleOutsideTap() {
        handleDoneButtonTap()
    }

    func configure(isPresented: Bool, parentTitle: String) {
        headerLabel.text = "为「\(parentTitle)」添加子步"

        if isPresented && !isActive {
            isActive = true
            isProgrammaticDismiss = false
            barCard.isHidden = false
            barCard.alpha = 1
            refreshActionButtonAppearance()
            if window != nil {
                textField.becomeFirstResponder()
            } else {
                pendingFocus = true
            }
        } else if !isPresented && isActive {
            isActive = false
            pendingFocus = false
            isProgrammaticDismiss = true
            if textField.isFirstResponder {
                textField.resignFirstResponder()
            }
            barCard.alpha = 0
            barCard.isHidden = true
            textField.text = ""
            refreshActionButtonAppearance()
        }
    }

    func refreshActionButtonAppearance() {
        let trimmed = (textField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let symbolName = trimmed.isEmpty ? "xmark.circle.fill" : "arrow.up.circle.fill"
        let cfg = UIImage.SymbolConfiguration(pointSize: 21, weight: .regular)
        actionButton.setImage(UIImage(systemName: symbolName, withConfiguration: cfg), for: .normal)
        actionButton.tintColor = trimmed.isEmpty ? Self.textSecondaryColor.withAlphaComponent(0.6) : Self.primaryColor
        actionButton.accessibilityLabel = trimmed.isEmpty ? "关闭输入栏" : "添入子步骤"
    }

    func handleReturnOrSendTap() {
        let trimmed = (textField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            handleDoneButtonTap()
            return
        }
        coordinator?.onSubmit(trimmed)
        textField.text = ""
        refreshActionButtonAppearance()
        if isActive && !textField.isFirstResponder {
            textField.becomeFirstResponder()
        }
    }

    func handleDoneButtonTap() {
        let trimmed = (textField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            coordinator?.onSubmit(trimmed)
        }
        textField.text = ""
        refreshActionButtonAppearance()
        if textField.isFirstResponder {
            textField.resignFirstResponder()
        } else {
            finishDismiss()
        }
    }

    private func finishDismiss() {
        let wasActive = isActive
        let wasProgrammatic = isProgrammaticDismiss
        isActive = false
        pendingFocus = false
        isProgrammaticDismiss = false
        barCard.alpha = 0
        barCard.isHidden = true
        textField.text = ""
        refreshActionButtonAppearance()
        if wasActive && !wasProgrammatic {
            coordinator?.onDismiss()
        }
    }
}

extension SubStepKeyboardOverlayView: UIGestureRecognizerDelegate {
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard gestureRecognizer === dismissTapGesture else { return true }
        let loc = touch.location(in: barCard)
        return !barCard.bounds.contains(loc)
    }
}
