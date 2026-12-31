// ARMOR-IOS-CONTROL - More: the server and its two addresses, the lock of the phone, the language, the help, and signing out.
// Copyright (C) 2026 JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>. GPL-3.0-or-later.
import SwiftUI
import ArmorCore
import UserNotifications

/// The subject line of the shared report: a name, the same in every language (the Android app sends the same one).
private let diagnosticSubject = "A.R.M.O.R. diagnostic report"

struct MoreView: View {
    @EnvironmentObject var model: AppModel
    @State private var confirmSignOut = false
    @State private var notificationsAllowed: Bool?

    /// The report to share (see DiagnosticReport): built when the screen is drawn, so it holds the latest answers of the server.
    private var diagnosticText: String {
        let bundle = Bundle.main
        return DiagnosticReport.render(DiagnosticInfo(
            appVersion: bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "-", appBuild: bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "-",
            systemVersion: UIDevice.current.systemVersion, device: UIDevice.current.model, language: model.language, origin: model.activeOrigin ?? "", role: model.state.facts.role,
            notificationsAllowed: notificationsAllowed, recent: DiagnosticLog.shared.recent(), nowMs: Int64(Date().timeIntervalSince1970 * 1000)))
    }

    private var roleName: String {
        switch model.state.facts.role {
        case "admin": return model.tr("Administrador")
        case "operator": return model.tr("Operador")
        case "viewer": return model.tr("Solo mirar")
        case "": return "-"
        default: return model.state.facts.role
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink(model.tr("Servidor")) { ServerSettings() }
                    NavigationLink(model.tr("Bloqueo con el teléfono")) { LockSettingsView() }
                    NavigationLink(model.tr("Seguridad")) { SecurityView() }
                    NavigationLink(model.tr("Idioma")) { LanguageView() }
                    NavigationLink(model.tr("Qué avisos quiero")) { NoticeSettingsView() }
                    NavigationLink(model.tr("Sonido de cada aviso")) { SoundSettingsView() }
                    NavigationLink(model.tr("Voz de las alarmas")) { VoiceSettingsView() }
                    NavigationLink(model.tr("Recordatorio al salir de casa")) { PresenceView() }
                    NavigationLink(model.tr("Orden hablada al servidor")) { SpokenTurnSettingsView() }
                    NavigationLink(model.tr("Ayuda")) { HelpView() }
                    NavigationLink(model.tr("Dispositivos")) { DevicesView() }
                    NavigationLink(model.tr("Grabaciones")) { EvidenceView() }
                    NavigationLink(model.tr("Radar")) { RadarView() }
                    NavigationLink(model.tr("Meteorología")) { WeatherView() }
                    if model.state.facts.canChange { NavigationLink(model.tr("Informes")) { ReportsView() } }
                    if model.state.facts.canChange {
                        NavigationLink(model.tr("Solar")) { SolarView() }
                        NavigationLink(model.tr("Eléctrica")) { ElectricalView() }
                        NavigationLink(model.tr("Red")) { NetworkView() }
                        NavigationLink(model.tr("Servicios")) { ServicesView() }
                        NavigationLink(model.tr("Salud de los nodos")) { NodeHealthScreen() }
                    }
                    if model.state.facts.isAdmin { NavigationLink(model.tr("Mantenimiento de baterías")) { BatteryView() } }
                    if model.state.facts.isAdmin || model.state.facts.can(CapabilityAction.operate) { NavigationLink(model.tr("Modo mantenimiento de baterías")) { BatteryServiceView() } }
                    if model.state.facts.isAdmin { NavigationLink(model.tr("Control de nodos")) { NodeControlView() } }
                    if model.state.facts.isAdmin { NavigationLink(model.tr("Actualizar el equipo")) { MachineUpdateView() } }
                    NavigationLink(model.tr("Configurar nodos")) { NodesView() }
                    NavigationLink(model.tr("Configurar un nodo")) { NodeSetupView() }
                }.listRowBackground(Theme.surface)
                Section {
                    LabeledContent(model.tr("Usuario"), value: roleName)
                    LabeledContent(model.tr("Servidor"), value: model.activeOrigin ?? "-")
                    LabeledContent(model.tr("Versión"), value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "-")
                    ShareLink(item: diagnosticText, subject: Text(diagnosticSubject)) { Label(model.tr("Compartir diagnóstico"), systemImage: "square.and.arrow.up") }
                    Button(model.tr("Cerrar sesión"), role: .destructive) { confirmSignOut = true }
                } footer: { Text(model.tr("«Compartir diagnóstico» prepara un informe sin contraseñas ni datos privados para quien te ayude; tú eliges con qué aplicación enviarlo.")) }
                .listRowBackground(Theme.surface)
            }
            .scrollContentBackground(.hidden).background(Theme.background)
            .navigationTitle(model.tr("Más"))
            .task {
                let settings = await UNUserNotificationCenter.current().notificationSettings()
                notificationsAllowed = settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
            }
            .confirmationDialog(model.tr("¿Cerrar sesión?"), isPresented: $confirmSignOut, titleVisibility: .visible) {
                Button(model.tr("Cerrar sesión"), role: .destructive) { Task { await model.signOut() } }
                Button(model.tr("Cancelar"), role: .cancel) {}
            } message: { Text(model.tr("Dejarás de recibir avisos en este móvil hasta que vuelvas a entrar.")) }
        }
    }
}

struct ServerSettings: View {
    @EnvironmentObject var model: AppModel
    @State private var draft = SavedInstallation()
    @State private var qr = ""

    var body: some View {
        Form {
            Section(header: Text(model.tr("Servidor"))) { AddressFields(draft: $draft) }
            Section {
                Button(model.tr("Guardar y volver a conectar")) {
                    Task { await model.saveAndReconnect(draft) }
                }
                if let problem = model.problem { Text(problem.message(model.translator)).foregroundColor(Theme.amber) }
            }
            Section(header: Text(model.tr("Certificado del servidor")), footer: Text(model.tr("La primera vez que se conecta por https, la app recuerda la clave del certificado de tu instalación. Si cambia, no se conecta y te lo dice. También puedes emparejarla pegando el texto del código QR que muestra Studio (armor-pin:…)."))) {
                TextField("armor-pin:…", text: $qr).textInputAutocapitalization(.never).autocorrectionDisabled()
                Button(model.tr("Emparejar")) {
                    if model.pair(qr: qr) { model.show(model.tr("Servidor emparejado."), error: false); qr = "" } else { model.show(model.tr("Ese código no es correcto."), error: true) }
                }.disabled(qr.isEmpty)
                Button(model.tr("Olvidar los certificados guardados"), role: .destructive) { model.forgetPins() }
                Toggle(model.tr("Exigir la cadena y el certificado emparejado"), isOn: Binding(get: { model.pins.strictChain }, set: { model.pins.strictChain = $0 }))
                Toggle(model.tr("No usar http sin cifrar con un servidor que ya respondió por https"), isOn: Binding(get: { model.schemes.enabled }, set: { model.schemes.enabled = $0 }))
                Text(model.tr("Con el interruptor encendido, un servidor emparejado de nuevo solo se acepta si la cadena que presenta lleva hasta el certificado guardado al emparejar, y no solo si la clave coincide.")).font(.footnote).foregroundColor(Theme.muted)
                if model.pins.strictChain && model.hasLegacyPin { Text(model.tr("Este servidor se emparejó antes de que la app guardara su certificado: sigue funcionando, pero solo se comprueba la clave. Olvida los certificados guardados y vuelve a emparejar para la comprobación completa.")).font(.footnote).foregroundColor(Theme.amber) }
            }
        }
        .navigationTitle(model.tr("Servidor"))
        .onAppear { draft = model.installation }
    }
}

struct LockSettingsView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        let status = model.lockStatus
        Form {
            Section(footer: Text(availabilityText(status))) {
                Toggle(model.tr("Pedirlo para armar, desarmar, silenciar y desbloquear"), isOn: Binding(get: { status.sensitiveOn }, set: { on in Task { await model.setSensitiveLock(on) } }))
                    .disabled(status.sensitiveForced)
                if status.sensitiveForced { Text(model.tr("Tu administrador lo exige en este servidor.")).font(.caption).foregroundColor(Theme.amber) }
                Toggle(model.tr("Pedirlo también para abrir la aplicación"), isOn: Binding(get: { status.openOn }, set: { on in Task { await model.setOpenLock(on) } }))
                    .disabled(status.openForced)
                Text(model.tr("Desactivado por defecto. Siempre queda la salida de entrar con la contraseña.")).font(.caption).foregroundColor(Theme.muted)
                Picker(model.tr("Una comprobación vale durante"), selection: Binding(get: { status.graceSeconds }, set: { model.setGrace($0) })) {
                    ForEach(LockSettings.graceChoices, id: \.self) { seconds in Text(graceText(seconds)).tag(seconds) }
                }
            }
            if status.unmet {
                Section { Text(model.tr("Lo pide el servidor o lo has pedido tú, pero este teléfono no tiene código de acceso: de momento no se pedirá nada. Pon un código en Ajustes del iPhone.")).foregroundColor(Theme.amber) }
            }
            Section(footer: Text(model.tr("Desactivado por defecto. La sesión guardada y el acceso recordado solo se pueden leer con el teléfono desbloqueado."))) {
                Toggle(model.tr("Atar la clave de la sesión al desbloqueo del teléfono"), isOn: Binding(get: { model.tiedToUnlock }, set: { on in Task { await model.setTiedToUnlock(on) } }))
                if model.tiedToUnlock {
                    Text(model.tr("Aviso: con esto, tras reiniciar el teléfono, las alarmas no llegarán hasta que lo desbloquees por primera vez.")).font(.caption).foregroundColor(Theme.amber)
                }
            }
            Section(footer: Text(model.tr("Desactivado por defecto. Si tu administrador lo permite, este teléfono guarda una clave que no sale de él y renueva la sesión firmando un reto, sin pedirte otra vez la contraseña y el código. Tu administrador puede cerrarlo desde Studio."))) {
                Toggle(model.tr("Teléfono de confianza"), isOn: Binding(get: { model.trustedOn }, set: { on in Task { await model.setTrusted(on) } }))
                    .disabled(!model.trustedOffered && !model.trustedOn)
                if !model.trustedOffered {
                    Text(model.tr("Tu administrador no ha activado los teléfonos de confianza en este servidor.")).font(.caption).foregroundColor(Theme.muted)
                }
            }
        }
        .navigationTitle(model.tr("Bloqueo con el teléfono"))
    }

    private func availabilityText(_ status: LockStatus) -> String {
        switch status.availability {
        case .biometric: return model.tr("Este teléfono tiene Face ID o Touch ID, y su código como alternativa.")
        case .deviceCredential: return model.tr("Este teléfono solo tiene código de acceso: se pedirá eso.")
        case .none: return model.tr("Este teléfono no tiene código de acceso: sin él no se puede pedir nada.")
        }
    }

    private func graceText(_ seconds: Int) -> String {
        switch seconds {
        case 0: return model.tr("Cada vez")
        case 30: return model.trf("%d segundos", 30)
        default: return model.trf("%d minutos", seconds / 60)
        }
    }
}

struct LanguageView: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        List {
            Section(footer: Text(model.tr("El idioma de la app. Si no eliges uno, usa el del móvil cuando es uno de estos ocho."))) {
                ForEach(Translator.languages, id: \.code) { language in
                    Button { model.chooseLanguage(language.code) } label: {
                        HStack { Text(language.name).foregroundColor(.white); Spacer(); if model.language == language.code { Image(systemName: "checkmark").foregroundColor(Theme.accent) } }
                    }
                }
            }
        }
        .navigationTitle(model.tr("Idioma"))
    }
}

struct DevicesView: View {
    @EnvironmentObject var model: AppModel
    @State private var devices: [SiteDevice]?
    @State private var failed = false
    @State private var confirm: (SiteDevice, String)?

    var body: some View {
        List {
            // a list that could not be read is not an empty one
            if failed { Text(model.tr("No se pudo leer la lista de dispositivos.")).foregroundColor(Theme.amber) }
            else if devices == nil { Text(model.tr("Buscando datos…")).foregroundColor(Theme.muted) }
            else if devices?.isEmpty == true { Text(model.tr("Sin dispositivos")).foregroundColor(Theme.muted) }
            ForEach(devices ?? []) { device in
                VStack(alignment: .leading, spacing: 6) {
                    HStack { Text(device.name); Spacer(); Pill(text: device.online ? model.tr("en línea") : model.tr("fuera de línea"), color: device.online ? Theme.ok : Theme.amber) }
                    if device.canCommand, model.state.facts.canChange {
                        HStack {
                            Button(model.tr("Encender")) { run(device, "on") }
                            Button(model.tr("Apagar")) { run(device, "off") }
                        }.buttonStyle(.bordered).tint(Theme.accent)
                    }
                }.listRowBackground(Theme.surface)
            }
        }
        .scrollContentBackground(.hidden).background(Theme.background)
        .navigationTitle(model.tr("Dispositivos"))
        .task { await load() }
        .refreshable { await load() }
        .alert(model.tr("Confirmar"), isPresented: Binding(get: { confirm != nil }, set: { if !$0 { confirm = nil } })) {
            Button(model.tr("Confirmar"), role: .destructive) { if let (device, command) = confirm { confirm = nil; Task { await send(device, command, true) } } }
            Button(model.tr("Cancelar"), role: .cancel) { confirm = nil }
        } message: { Text(confirm.map { question($0.0, $0.1) } ?? "") }
    }

    private func load() async {
        guard let origin = model.activeOrigin else { return }
        do { devices = try await model.controller.api.devices(origin); failed = false } catch { failed = true }
    }

    private func run(_ device: SiteDevice, _ command: String) {
        if device.risk == "circuit" || device.risk == "critical" { confirm = (device, command) } else { Task { await send(device, command, false) } }
    }

    private func question(_ device: SiteDevice, _ command: String) -> String {
        let verb = command == "on" ? model.tr("conectar") : model.tr("cortar")
        if device.risk == "circuit" { return model.trf("«%s» es un circuito del cuadro eléctrico. ¿Seguro que quieres %s su alimentación?", device.name, verb) }
        return model.trf("«%s» es crítico (un congelador, una bomba, la alarma...). Solo un administrador puede ordenarlo. ¿Seguro que quieres %s su alimentación?", device.name, verb)
    }

    private func send(_ device: SiteDevice, _ command: String, _ confirmed: Bool) async {
        await model.order(waiting: model.trf("Ordenar a %s", device.name)) { asker in try await model.controller.command(device: device, command: command, confirmed: confirmed, asker: asker) }
        await load()
    }
}
