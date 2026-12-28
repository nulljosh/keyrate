import AuthenticationServices
import CryptoKit
import SwiftUI

/// Settings as the system draws them: a grouped form, here in the tab on iPhone and iPad and in the Mac's Settings window.
struct SettingsScreen: View {
    @ObservedObject private var pro = ProStore.shared
    @AppStorage("appearance") private var appearance = Appearance.system

    var body: some View {
        Form {
            if ProStore.canSell {
                Section { ProRow() } header: { Text("Keyrate Pro") } footer: { ProFooter() }
            }
            AccountSection()
            WordsSection()
            Section("Appearance") {
                Picker("Appearance", selection: $appearance) {
                    ForEach(Appearance.allCases) { Text($0 == .system ? "Auto" : $0.label).tag($0) }
                }
                .pickerStyle(.segmented).labelsHidden()
            }
        }
        .formStyle(.grouped)
        #if os(iOS)
        .navigationTitle("Settings")
        #endif
    }
}

// MARK: - Account

private struct AccountSection: View {
    @ObservedObject private var account = Account.shared
    @State private var email = ""
    @State private var password = ""
    @State private var signingUp = false
    @State private var message: (text: String, bad: Bool)?
    @State private var confirming = false
    @State private var nonce = ""

    /// Turn on once the app is signed with the Sign in with Apple entitlement; without it every request fails.
    private static let appleSignIn = false
    /// Google and GitHub: the code is in; turn on once their OAuth apps exist.
    private static let otherSignIns = false

    var body: some View {
        Section {
            if let who = account.email { signedIn(who) } else { signedOut }
        } header: {
            Text("Account")
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                if let message { Text(message.text).foregroundStyle(message.bad ? Color.red : Color.accentColor) }
                Text(account.email == nil ? "One account for Keyrate and the other Jaybulb apps." : "Your results stay on this device. Syncing bests comes later.")
            }
        }
    }

    @ViewBuilder private func signedIn(_ who: String) -> some View {
        Label(who, systemImage: "person.crop.circle.fill")
        Button("Log Out") { Task { await account.logOut(); say("Logged out.") } }
        Button("Delete Account", role: .destructive) { confirming = true }
            .confirmationDialog("Delete your account?", isPresented: $confirming, titleVisibility: .visible) {
                Button("Delete Account", role: .destructive, action: delete)
            } message: { Text("This can't be undone. Results on this device stay.") }
    }

    @ViewBuilder private var signedOut: some View {
        Picker("Log in or sign up", selection: $signingUp) {
            Text("Log In").tag(false)
            Text("Sign Up").tag(true)
        }
        .pickerStyle(.segmented).labelsHidden()
        .onChange(of: signingUp) { _ in message = nil }
        // Apple, Google, GitHub: hidden until they work. App Review rejects buttons that don't (2.1).
        if Self.appleSignIn {
            Button { startApple() } label: { Label(signingUp ? "Sign up with Apple" : "Sign in with Apple", systemImage: "applelogo") }
        }
        if Self.otherSignIns {
            Button("Continue with Google") { startWeb("google", "Signed in with Google") }
            Button("Continue with GitHub") { startWeb("github", "Signed in with GitHub") }
        }
        TextField("Email", text: $email)
            .textContentType(.username).autocorrectionDisabled()
            #if os(iOS)
            .keyboardType(.emailAddress).textInputAutocapitalization(.never)
            #endif
        SecureField(signingUp ? "Password, 8 or more characters" : "Password", text: $password)
            .textContentType(.password).onSubmit(go)
        Button(signingUp ? "Create Account" : "Log In", action: go)
            .keyboardShortcut(.defaultAction)
            .disabled(account.busy || email.isEmpty || password.isEmpty)
        if !signingUp {
            Button("Forgot password?", action: reset).disabled(account.busy || email.isEmpty)
        }
    }

    private func say(_ t: String, bad: Bool = false) { message = (t, bad) }

    private func go() {
        let e = email.trimmingCharacters(in: .whitespaces)
        guard e.contains("@"), e.contains(".") else { return say("Enter a valid email address.", bad: true) }
        guard password.count >= 8 else { return say("Passwords are at least 8 characters.", bad: true) }
        Task {
            do {
                if signingUp { try await account.signUp(email: e, password: password); password = ""; signingUp = false; say("Check your email for a link to confirm your account, then log in.") }
                else { try await account.logIn(email: e, password: password); password = ""; message = nil }
            } catch { say(error.localizedDescription, bad: true) }
        }
    }

    @State private var appleFlow: AppleFlow?
    private func startApple() {
        nonce = UUID().uuidString
        let req = ASAuthorizationAppleIDProvider().createRequest()
        req.requestedScopes = [.email, .fullName]
        req.nonce = SHA256.hash(data: Data(nonce.utf8)).map { String(format: "%02x", $0) }.joined()
        let flow = AppleFlow { apple($0) }
        appleFlow = flow
        flow.run(req)
    }

    private func apple(_ result: Result<ASAuthorization, Error>) {
        switch result {
        case .success(let auth):
            guard let c = auth.credential as? ASAuthorizationAppleIDCredential, let t = c.identityToken, let token = String(data: t, encoding: .utf8) else {
                return say("Apple didn't send a sign-in token. Try again.", bad: true)
            }
            let name = [c.fullName?.givenName, c.fullName?.familyName].compactMap { $0 }.joined(separator: " ")
            Task { do { try await account.signInWithApple(idToken: token, nonce: nonce, fullName: name); message = nil } catch { say(error.localizedDescription, bad: true) } }
        case .failure(let e):
            if (e as? ASAuthorizationError)?.code == .canceled { return }
            say("Sign in with Apple isn't available on this device right now. Use email instead.", bad: true)
        }
    }

    @State private var webFlow: WebFlow?
    private func startWeb(_ provider: String, _ label: String) {
        var c = URLComponents(string: "https://api.jaybulb.com/auth/authorize")!
        c.queryItems = [URLQueryItem(name: "provider", value: provider), URLQueryItem(name: "redirect_to", value: "keyrate://sign-in")]
        let flow = WebFlow()
        webFlow = flow
        flow.run(c.url!) { result in
            switch result {
            case .success(let callback):
                Task { do { try await account.signInWithOAuth(callback: callback, label: label); message = nil } catch { say(error.localizedDescription, bad: true) } }
            case .failure(let e):
                if e is CancellationError { return }
                say("Sign in isn't available on this device right now. Use email instead.", bad: true)
            }
        }
    }

    private func reset() {
        Task {
            do { try await account.resetPassword(email: email.trimmingCharacters(in: .whitespaces)); say("If there is an account for that email, a reset link is on its way.") }
            catch { say(error.localizedDescription, bad: true) }
        }
    }

    private func delete() {
        Task {
            do { try await account.deleteAccount(); say("Your account is deleted.") } catch { say(error.localizedDescription, bad: true) }
        }
    }
}

/// Runs one Sign in with Apple request and hands back the result; held in state until it finishes.
private final class AppleFlow: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
    let done: (Result<ASAuthorization, Error>) -> Void
    init(_ done: @escaping (Result<ASAuthorization, Error>) -> Void) { self.done = done }
    func run(_ req: ASAuthorizationAppleIDRequest) {
        let c = ASAuthorizationController(authorizationRequests: [req]); c.delegate = self; c.presentationContextProvider = self; c.performRequests()
    }
    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization a: ASAuthorization) { done(.success(a)) }
    func authorizationController(controller: ASAuthorizationController, didCompleteWithError e: Error) { done(.failure(e)) }
    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        #if os(macOS)
        NSApp.keyWindow ?? NSApp.windows.first ?? ASPresentationAnchor()
        #else
        UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first ?? ASPresentationAnchor()
        #endif
    }
}

/// Runs one Google or GitHub sign-in in the system web sheet and hands back the keyrate:// callback; held in state until it finishes.
private final class WebFlow: NSObject, ASWebAuthenticationPresentationContextProviding {
    private var session: ASWebAuthenticationSession?
    func run(_ url: URL, done: @escaping (Result<URL, Error>) -> Void) {
        let s = ASWebAuthenticationSession(url: url, callbackURLScheme: "keyrate") { callback, error in
            if let callback { return done(.success(callback)) }
            let failure: Error = (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin ? CancellationError() : (error ?? CancellationError())
            done(.failure(failure))
        }
        s.presentationContextProvider = self
        session = s
        s.start()
    }
    func presentationAnchor(for _: ASWebAuthenticationSession) -> ASPresentationAnchor {
        #if os(macOS)
        NSApp.keyWindow ?? NSApp.windows.first ?? ASPresentationAnchor()
        #else
        UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.keyWindow }.first ?? ASPresentationAnchor()
        #endif
    }
}

// MARK: - Words

/// The language you type in and how many of its most common words the test draws from.
private struct WordsSection: View {
    @AppStorage("list") private var saved = ""
    private var list: WordList { WordList(saved: saved) }

    var body: some View {
        Section("Words") {
            Picker("Language", selection: Binding(get: { list.lang }, set: { saved = WordList(lang: $0, size: list.size).saved })) {
                ForEach(Lang.allCases, id: \.self) { Text($0.name).tag($0) }
            }
            Picker("Most common words", selection: Binding(get: { list.size }, set: { saved = WordList(lang: list.lang, size: $0).saved })) {
                ForEach(list.sizes.sorted(), id: \.self) { Text("\($0)").tag($0) }
            }
        }
    }
}
