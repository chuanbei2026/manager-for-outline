import SwiftUI
import CoreImage.CIFilterBuiltins
import OutlineManagerCore

/// Manage one access key: rename, set or clear its data limit, share its
/// `ss://` link (text + QR), and delete it.
struct AccessKeyDetailView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    let server: StoredServer
    let key: AccessKey
    let defaultLimit: DataLimit?
    let onChange: () async -> Void

    @State private var name: String
    @State private var hasCustomLimit: Bool
    @State private var limitValue: String
    @State private var limitUnit: ByteFormat.Unit = .gb
    @State private var busy = false
    @State private var errorMessage: String?
    @State private var confirmingDelete = false

    init(server: StoredServer, key: AccessKey, defaultLimit: DataLimit?, onChange: @escaping () async -> Void) {
        self.server = server
        self.key = key
        self.defaultLimit = defaultLimit
        self.onChange = onChange
        _name = State(initialValue: key.name ?? "")
        _hasCustomLimit = State(initialValue: key.dataLimit != nil)
        if let bytes = key.dataLimit?.bytes {
            _limitValue = State(initialValue: String(format: "%g", Double(bytes) / (1024 * 1024 * 1024)))
        } else {
            _limitValue = State(initialValue: "")
        }
    }

    private var client: (any OutlineManaging)? { try? model.client(for: server) }

    var body: some View {
        Form {
            if let errorMessage {
                Section {
                    Text(errorMessage).foregroundStyle(.red).font(.footnote)
                }
            }

            Section("Name") {
                TextField("Name", text: $name)
                    .autocorrectionDisabled()
                Button("Save name") { Task { await rename() } }
                    .disabled(busy || name == (key.name ?? ""))
            }

            if let url = key.accessUrl {
                Section {
                    Text(url)
                        .font(.system(.footnote, design: .monospaced))
                        .textSelection(.enabled)
                    HStack {
                        Button {
                            UIPasteboard.general.string = url
                        } label: { Label("Copy", systemImage: "doc.on.doc") }
                        Spacer()
                        ShareLink(item: url) { Label("Share", systemImage: "square.and.arrow.up") }
                    }
                    if let qr = Self.qrImage(from: url) {
                        Image(uiImage: qr)
                            .interpolation(.none)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: 220)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 8)
                    }
                } header: {
                    Text("Access key")
                } footer: {
                    Text("Share this with a client. They import it into the Outline app to connect.")
                }
            }

            Section {
                Toggle("Custom data limit", isOn: $hasCustomLimit)
                if hasCustomLimit {
                    HStack {
                        TextField("Amount", text: $limitValue)
                            .keyboardType(.decimalPad)
                        Picker("Unit", selection: $limitUnit) {
                            ForEach(ByteFormat.Unit.allCases, id: \.self) { unit in
                                Text(unit.label).tag(unit)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                    }
                    Button("Save data limit") { Task { await saveLimit() } }
                        .disabled(busy || ByteFormat.parse(limitValue, defaultUnit: limitUnit) == nil)
                } else if key.dataLimit != nil {
                    Button("Remove data limit") { Task { await removeLimit() } }
                        .disabled(busy)
                }
            } header: {
                Text("Data limit")
            } footer: {
                if !hasCustomLimit, let defaultLimit {
                    Text("Uses the server default of \(ByteFormat.string(defaultLimit.bytes)).")
                } else if !hasCustomLimit {
                    Text("No limit: this key can transfer any amount.")
                }
            }

            Section {
                Button(role: .destructive) {
                    confirmingDelete = true
                } label: {
                    Label("Delete access key", systemImage: "trash")
                }
                .disabled(busy)
            }
        }
        .navigationTitle(key.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Delete \(key.displayName)?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { Task { await delete() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The client using this key will lose access. This can't be undone.")
        }
    }

    // MARK: - Actions

    private func rename() async {
        await run {
            try await client?.renameAccessKey(id: key.id, name: name.trimmingCharacters(in: .whitespaces))
        }
    }

    private func saveLimit() async {
        guard let bytes = ByteFormat.parse(limitValue, defaultUnit: limitUnit) else { return }
        await run { try await client?.setDataLimit(keyId: key.id, bytes: bytes) }
    }

    private func removeLimit() async {
        await run { try await client?.removeDataLimit(keyId: key.id) }
    }

    private func delete() async {
        await run(dismissAfter: true) { try await client?.deleteAccessKey(id: key.id) }
    }

    private func run(dismissAfter: Bool = false, _ work: @escaping () async throws -> Void) async {
        busy = true
        defer { busy = false }
        do {
            try await work()
            await onChange()
            if dismissAfter { dismiss() }
        } catch let error as OutlineAPIError {
            errorMessage = error.message
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - QR

    static func qrImage(from string: String) -> UIImage? {
        let context = CIContext()
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        guard let cg = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}
