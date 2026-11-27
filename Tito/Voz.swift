import AVFoundation
import Foundation
import Speech

/// Escucha lo que dice Rafa y lo convierte en texto.
final class Oido {
    private let reconocedor: SFSpeechRecognizer? =
        SFSpeechRecognizer(locale: Locale(identifier: "es-CO")) ?? SFSpeechRecognizer(locale: Locale(identifier: "es-ES"))
    private var motor = AVAudioEngine()
    private var peticion: SFSpeechAudioBufferRecognitionRequest?
    private var tarea: SFSpeechRecognitionTask?
    private var silencio: DispatchWorkItem?
    private var limite: DispatchWorkItem?
    private var ultimo = ""
    private var terminado = true
    private var tapPuesto = false

    /// Texto mientras habla.
    var alParcial: ((String) -> Void)?
    /// Texto final (vacío si no entendió nada).
    var alTerminar: ((String) -> Void)?

    static func pedirPermisos() async -> Bool {
        let voz: Bool
        switch SFSpeechRecognizer.authorizationStatus() {
        case .authorized: voz = true
        case .notDetermined:
            voz = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
                DispatchQueue.main.async {
                    SFSpeechRecognizer.requestAuthorization { estado in
                        c.resume(returning: estado == .authorized)
                    }
                }
            }
        default: voz = false
        }
        guard voz else { return false }
        switch AVAudioApplication.shared.recordPermission {
        case .granted: return true
        case .undetermined:
            return await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
                DispatchQueue.main.async {
                    AVAudioApplication.requestRecordPermission { ok in c.resume(returning: ok) }
                }
            }
        default: return false
        }
    }

    func empezar() throws {
        detenerMotor()
        guard let reconocedor = reconocedor, reconocedor.isAvailable else {
            throw NSError(domain: "Tito", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "El reconocimiento de voz no está disponible ahora."])
        }
        let sesion = AVAudioSession.sharedInstance()
        try sesion.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
        try sesion.setActive(true, options: .notifyOthersOnDeactivation)

        let nueva = SFSpeechAudioBufferRecognitionRequest()
        nueva.shouldReportPartialResults = true
        nueva.taskHint = .dictation
        peticion = nueva
        ultimo = ""
        terminado = false

        // Motor nuevo cada vez: así toma el formato actual del micrófono.
        motor = AVAudioEngine()
        let entrada = motor.inputNode
        let formato = entrada.outputFormat(forBus: 0)
        guard formato.sampleRate > 0, formato.channelCount > 0 else {
            throw NSError(domain: "Tito", code: 2,
                          userInfo: [NSLocalizedDescriptionKey: "No pude usar el micrófono. Cierra otras apps que lo estén usando."])
        }
        entrada.installTap(onBus: 0, bufferSize: 1024, format: formato) { buffer, _ in
            nueva.append(buffer)
        }
        tapPuesto = true
        motor.prepare()
        try motor.start()

        tarea = reconocedor.recognitionTask(with: nueva) { [weak self] resultado, error in
            DispatchQueue.main.async {
                guard let self, !self.terminado else { return }
                if let resultado {
                    self.ultimo = resultado.bestTranscription.formattedString
                    self.alParcial?(self.ultimo)
                    self.programarSilencio()
                    if resultado.isFinal { self.finalizar() }
                } else if error != nil {
                    self.finalizar()
                }
            }
        }

        // Si no dice nada en 7 s, o habla más de 15 s, se corta.
        let corte = DispatchWorkItem { [weak self] in self?.finalizar() }
        limite = corte
        DispatchQueue.main.asyncAfter(deadline: .now() + 15, execute: corte)
        programarSilencio(segundos: 7)
    }

    private func programarSilencio(segundos: Double = 1.6) {
        silencio?.cancel()
        let item = DispatchWorkItem { [weak self] in self?.finalizar() }
        silencio = item
        DispatchQueue.main.asyncAfter(deadline: .now() + segundos, execute: item)
    }

    /// Termina de escuchar y entrega el texto.
    func finalizar() {
        guard !terminado else { return }
        terminado = true
        silencio?.cancel()
        limite?.cancel()
        detenerMotor()
        alTerminar?(ultimo.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// Cancela sin entregar nada.
    func cancelar() {
        terminado = true
        silencio?.cancel()
        limite?.cancel()
        detenerMotor()
    }

    private func detenerMotor() {
        if motor.isRunning { motor.stop() }
        if tapPuesto {
            motor.inputNode.removeTap(onBus: 0)
            tapPuesto = false
        }
        peticion?.endAudio()
        tarea?.cancel()
        peticion = nil
        tarea = nil
    }
}

/// Sonidos de Tito: su balbuceo tierno y un audio en silencio para mantenerlo despierto.
final class Sonidos {
    private var voz: AVAudioPlayer?
    private var despierto: AVAudioPlayer?
    private let frecuencia = 22050

    func balbucear(_ texto: String) {
        let silabas = max(3, min(14, texto.count / 5))
        prepararSesionReproduccion()
        voz = try? AVAudioPlayer(data: wav(balbuceo(silabas: silabas)))
        voz?.volume = 0.9
        voz?.play()
    }

    /// Reproduce silencio en bucle: así iOS deja a Tito trabajar en segundo plano mientras corre una tarea.
    func mantenerDespierto(_ activo: Bool) {
        if activo {
            if despierto?.isPlaying == true { return }
            prepararSesionReproduccion()
            let muestras = [Int16](repeating: 0, count: frecuencia * 2)
            despierto = try? AVAudioPlayer(data: wav(muestras))
            despierto?.numberOfLoops = -1
            despierto?.volume = 0
            despierto?.play()
        } else {
            despierto?.stop()
            despierto = nil
        }
    }

    private func prepararSesionReproduccion() {
        let sesion = AVAudioSession.sharedInstance()
        try? sesion.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? sesion.setActive(true)
    }

    private func balbuceo(silabas: Int) -> [Int16] {
        var muestras: [Int16] = []
        var base = Double.random(in: 560...680)
        for i in 0..<silabas {
            let dur = Double.random(in: 0.065...0.11)
            let n = Int(dur * Double(frecuencia))
            let tono = base * Double.random(in: 0.88...1.22) * (i == silabas - 1 ? 1.18 : 1)
            let desliz = Double.random(in: -0.25...0.3)
            var fase = 0.0
            for k in 0..<n {
                let t = Double(k) / Double(n)
                let f = tono * (1 + desliz * t)
                fase += 2 * Double.pi * f / Double(frecuencia)
                let envolvente = min(1, t * 8) * min(1, (1 - t) * 5)
                let s = (sin(fase) * 0.62 + sin(fase * 2) * 0.22 + sin(fase * 3) * 0.08) * envolvente
                muestras.append(Int16(max(-1, min(1, s * 0.55)) * 32767))
            }
            let pausa = Int(Double.random(in: 0.018...0.05) * Double(frecuencia))
            muestras.append(contentsOf: [Int16](repeating: 0, count: pausa))
            base *= Double.random(in: 0.97...1.04)
        }
        return muestras
    }

    private func wav(_ muestras: [Int16]) -> Data {
        var d = Data()
        func agregar<T>(_ v: T) { var x = v; d.append(Data(bytes: &x, count: MemoryLayout<T>.size)) }
        let bytes = UInt32(muestras.count * 2)
        d.append("RIFF".data(using: .ascii)!)
        agregar(UInt32(36) + bytes)
        d.append("WAVEfmt ".data(using: .ascii)!)
        agregar(UInt32(16)); agregar(UInt16(1)); agregar(UInt16(1))
        agregar(UInt32(frecuencia)); agregar(UInt32(frecuencia * 2))
        agregar(UInt16(2)); agregar(UInt16(16))
        d.append("data".data(using: .ascii)!)
        agregar(bytes)
        muestras.withUnsafeBufferPointer { d.append(Data(buffer: $0)) }
        return d
    }
}
