import Foundation
import Observation
import Supabase
import SwiftUI

@MainActor
@Observable
final class AuthenticationStore {
    static let emailConfirmationURL = URL(string: "bookworm://auth/callback")!

    private(set) var userID: UUID?
    private(set) var email: String?
    private(set) var isRestoringSession: Bool
    private(set) var isSubmitting = false
    private(set) var errorMessage: String?
    private(set) var noticeMessage: String?

    private let client: SupabaseClient?
    private let configurationError: String?
    private var authStateTask: Task<Void, Never>?

    init(client: SupabaseClient?, configurationError: String? = nil) {
        self.client = client
        self.configurationError = configurationError
        isRestoringSession = client != nil
    }

    var isAuthenticated: Bool { userID != nil }

    var unavailableMessage: String? {
        guard client == nil else { return nil }
        return configurationError ?? "Supabase is not configured on this device."
    }

    func start() {
        guard authStateTask == nil, let client else {
            isRestoringSession = false
            return
        }

        authStateTask = Task { [weak self] in
            for await (event, session) in client.auth.authStateChanges {
                guard !Task.isCancelled else { return }

                if event == .initialSession, session != nil {
                    do {
                        let validSession = try await client.auth.session
                        self?.apply(user: validSession.user)
                    } catch {
                        self?.apply(user: nil)
                    }
                } else {
                    self?.apply(user: session?.user)
                }
                self?.isRestoringSession = false
            }
        }
    }

    func signIn(email: String, password: String) async {
        guard let client else { return }
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard validate(email: email, password: password, isSignUp: false) else { return }

        await performRequest {
            let session = try await client.auth.signIn(email: email, password: password)
            apply(user: session.user)
        }
    }

    func signUp(email: String, password: String) async {
        guard let client else { return }
        let email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard validate(email: email, password: password, isSignUp: true) else { return }

        await performRequest {
            let response = try await client.auth.signUp(
                email: email,
                password: password,
                redirectTo: Self.emailConfirmationURL
            )
            if let session = response.session {
                apply(user: session.user)
            } else {
                noticeMessage = "Check your email to confirm your account, then sign in."
            }
        }
    }

    func handleOpenURL(_ url: URL) async {
        guard
            url.scheme == Self.emailConfirmationURL.scheme,
            url.host == Self.emailConfirmationURL.host,
            url.path == Self.emailConfirmationURL.path,
            let client
        else { return }

        await performRequest {
            let session = try await client.auth.session(from: url)
            apply(user: session.user)
            noticeMessage = "Your email address is confirmed."
        }
    }

    func signOut() async {
        guard let client else { return }
        await performRequest {
            try await client.auth.signOut()
            apply(user: nil)
        }
    }

    func clearMessages() {
        errorMessage = nil
        noticeMessage = nil
    }

    private func validate(email: String, password: String, isSignUp: Bool) -> Bool {
        clearMessages()

        guard email.contains("@"), email.contains("."), !email.contains(" ") else {
            errorMessage = "Enter a valid email address."
            return false
        }
        guard !password.isEmpty else {
            errorMessage = "Enter your password."
            return false
        }
        guard !isSignUp || password.count >= 6 else {
            errorMessage = "Use a password with at least 6 characters."
            return false
        }
        return true
    }

    private func performRequest(_ request: () async throws -> Void) async {
        clearMessages()
        isSubmitting = true
        defer { isSubmitting = false }

        do {
            try await request()
        } catch {
            errorMessage = safeMessage(for: error)
        }
    }

    private func apply(user: User?) {
        userID = user?.id
        email = user?.email
    }

    private func safeMessage(for error: Error) -> String {
        guard let authError = error as? AuthError else {
            return "Unable to reach the authentication service. Check your connection and try again."
        }

        switch authError.errorCode {
        case .invalidCredentials:
            return "The email or password is incorrect."
        case .emailNotConfirmed:
            return "Confirm your email address before signing in."
        case .emailExists, .userAlreadyExists:
            return "An account already exists for this email address."
        case .weakPassword:
            return "That password does not meet the project's security requirements."
        case .overEmailSendRateLimit, .overRequestRateLimit:
            return "Too many attempts. Wait a moment and try again."
        case .signupDisabled, .emailProviderDisabled:
            return "Email sign-up is not enabled for this project."
        default:
            return "Authentication failed. Please try again."
        }
    }
}

struct AuthenticationGate<Content: View>: View {
    @Environment(AuthenticationStore.self) private var authentication
    let title: String
    let systemImage: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        if authentication.isRestoringSession {
            NavigationStack {
                ProgressView("Restoring your session…")
                    .navigationTitle(title)
            }
        } else if authentication.isAuthenticated {
            content()
        } else {
            AuthenticationView(title: title, systemImage: systemImage)
        }
    }
}

private struct AuthenticationView: View {
    private enum Mode: String, CaseIterable, Identifiable {
        case signIn = "Sign In"
        case signUp = "Create Account"

        var id: Self { self }
    }

    @Environment(AuthenticationStore.self) private var authentication
    let title: String
    let systemImage: String
    @State private var mode = Mode.signIn
    @State private var email = ""
    @State private var password = ""

    var body: some View {
        NavigationStack {
            if let unavailableMessage = authentication.unavailableMessage {
                MarketplaceUnavailableView(
                    title: title,
                    systemImage: systemImage,
                    message: unavailableMessage
                )
                .navigationTitle(title)
            } else {
            Form {
                Section {
                    Label("Sign in to use the marketplace", systemImage: systemImage)
                        .font(.headline)
                    Text("Home and Saved remain available without an account.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Section {
                    Picker("Authentication mode", selection: $mode) {
                            ForEach(Mode.allCases) { mode in
                                Text(mode.rawValue).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)

                        TextField("Email", text: $email)
                            .textContentType(.emailAddress)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()

                        SecureField("Password", text: $password)
                            .textContentType(mode == .signUp ? .newPassword : .password)
                            .onSubmit(submit)
                    }

                    if let errorMessage = authentication.errorMessage {
                        Section {
                            Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                                .foregroundStyle(.red)
                        }
                    }

                    if let noticeMessage = authentication.noticeMessage {
                        Section {
                            Label(noticeMessage, systemImage: "envelope.badge")
                                .foregroundStyle(.secondary)
                        }
                    }

                    Section {
                        Button(action: submit) {
                            HStack {
                                Spacer()
                                if authentication.isSubmitting {
                                    ProgressView()
                                } else {
                                    Text(mode.rawValue)
                                        .fontWeight(.semibold)
                                }
                                Spacer()
                            }
                        }
                        .disabled(authentication.isSubmitting)
                    }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationTitle(title)
            .onChange(of: mode) {
                authentication.clearMessages()
            }
            }
        }
    }

    private func submit() {
        Task {
            switch mode {
            case .signIn:
                await authentication.signIn(email: email, password: password)
            case .signUp:
                await authentication.signUp(email: email, password: password)
            }
        }
    }
}

private struct MarketplaceUnavailableView: View {
    let title: String
    let systemImage: String
    let message: String

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 18) {
                    Image(systemName: systemImage)
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 58, height: 58)
                        .background(Theme.accent, in: Circle())

                    Text(title == "Sell" ? "Give your books\na second life." : "Find your next\nwell-loved read.")
                        .font(.system(size: 38, weight: .bold, design: .serif))
                        .fixedSize(horizontal: false, vertical: true)

                    Text(message)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(Theme.hairline, lineWidth: 1)
                }

                VStack(alignment: .leading, spacing: 12) {
                    Label("Home and Saved remain available", systemImage: "books.vertical")
                        .font(.subheadline.weight(.semibold))
                    Text("You can keep browsing and tracking reading without an account. Marketplace selling and buying appear here once Supabase is configured.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 8)
            }
            .padding(20)
            .frame(maxWidth: 620, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.background)
    }
}

struct MarketplaceAccountMenu: View {
    @Environment(AuthenticationStore.self) private var authentication

    var body: some View {
        Menu {
            if let email = authentication.email {
                Text(email)
            }
            Button("Sign Out", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                Task { await authentication.signOut() }
            }
            .disabled(authentication.isSubmitting)
        } label: {
            Label("Account", systemImage: "person.crop.circle")
        }
        .accessibilityHint("Shows account details and sign out")
    }
}
