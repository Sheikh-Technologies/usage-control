import Cocoa
import SwiftUI
import ApplicationServices

// MARK: - Snapshot Models (V4 — Local-first, Zero Prompts, Honest Metrics)

struct SnapshotV4: Decodable {
    struct StorageInfo: Decodable {
        let dir: String?
        let config_exists: Bool?
        let db_exists: Bool?
        let snapshots_count: Int?
        let prompts_count: Int?
        let privacy: String?
    }
    struct MasterPromptStats: Decodable {
        let count: Int?
        let total_before: Int?
        let total_after: Int?
        let saved_tokens: Int?
        let saved_pct: Double?
        let today_count: Int?
        let today_saved: Int?
        let today_pct: Double?
    }
    struct SavingsSummary: Decodable {
        let total_saved_tokens: Int?
        let total_saved_pct: Double?
        let today_saved_tokens: Int?
        let today_saved_pct: Double?
        let rtk_saved_tokens: Int?
        let rtk_filtered_pct: Double?
        let rtk_today_saved: Int?
        let rtk_today_pct: Double?
        let master_prompt: MasterPromptStats?
        let installed_accelerators: Int?
        let total_accelerators: Int?
    }
    struct AcceleratorInfo: Decodable, Identifiable {
        let id: String
        let name: String
        let installed: Bool
        let status: String
        let measured: String
        let benefit: String
        let install_cmd: String
    }
    struct QuotaWindow: Decodable, Identifiable {
        var id: String { label }
        let label: String
        let used_pct: Double?
        let remaining_pct: Double?
        let reset_in: String?
        let sessions: Int?
        let tokens: Int?
        let cost_usd: Double?
        let detail: String?
        let source: String?
        let is_quota: Bool?
        let low_alert: Bool?
    }
    struct GpuInfo: Decodable {
        let available: Bool?
        let name: String?
        let utilization_pct: Double?
        let vram_used_mb: Int?
        let vram_total_mb: Int?
        let source: String?
    }
    struct SpeedInfo: Decodable {
        let tok_per_sec: Double?
        let avg_tok_per_sec: Double?
        let source: String?
        let provider_id: String?
    }
    struct ClientHealth: Decodable, Identifiable {
        let id: String
        let name: String
        let rtk: Bool
        let code_mode: Bool
        let graphify: Bool
        let repomix: Bool
        let score: Int
        let status: String
        let note: String
    }
    struct ProviderInfo: Decodable, Identifiable {
        let id: String
        let name: String
        let plan: String?
        let model: String?
        let status: String?
        let is_active: Bool?
        let windows: [QuotaWindow]?
        let context_used: Int?
        let context_window: Int?
        let context_pct: Double?
        let tok_per_sec: Double?
        let avg_tok_per_sec: Double?
        let speed_source: String?
        let needs_compact: Bool?
        let low_remaining_alert: Bool?
        let min_remaining_pct: Double?
        let quota_source: String?
    }
    struct AlertItem: Decodable, Identifiable {
        var id: String { "\(provider_id ?? "")-\(window ?? "")" }
        let provider_id: String?
        let provider: String?
        let model: String?
        let window: String?
        let remaining_pct: Double?
        let reset_in: String?
        let is_active_provider: Bool?
        let message: String?
    }
    struct CompactAlert: Decodable, Identifiable {
        var id: String { "\(provider_id ?? "")-\(model ?? "")" }
        let provider_id: String?
        let provider: String?
        let model: String?
        let context_pct: Double?
        let is_active_provider: Bool?
        let message: String?
    }
    struct SkillItem: Decodable, Identifiable {
        var id: String { "\(source ?? "local"):\(name)" }
        let name: String
        let source: String?
        let enabled: Bool
        let builtin: Bool?
        let is_symlink: Bool?
        let description: String?
        let body: String?
    }

    let schema_version: String?
    let generated_at: String?
    let active_provider_id: String?
    let active_provider_mode: String?
    let pinned_provider: String?
    let storage: StorageInfo?
    let gpu: GpuInfo?
    let speed: SpeedInfo?
    let clients: [ClientHealth]?
    let accelerators: [AcceleratorInfo]?
    let savings: SavingsSummary?
    let providers: [ProviderInfo]?
    let alerts: [AlertItem]?
    let compact_alerts: [CompactAlert]?
    let skills: [SkillItem]?
    let builtin_skills_count: Int?
}

// MARK: - Master Prompt Engine (Anthropic Context Engineering + OpenAI Reasoning Guide + Karpathy)

enum MasterPromptMode: String, CaseIterable {
    case compact = "compact"
    case structured = "structured"
    case caveman = "caveman"

    var label: String {
        switch self {
        case .compact: return "Compact"
        case .structured: return "Structuré"
        case .caveman: return "Caveman"
        }
    }
}

struct MasterPromptConfig {
    var mode: MasterPromptMode = .compact
    var caveman: Bool = false
    var optimumFrontier: Bool = true
    var karpathy: Bool = true
    var pocock: Bool = true
    var ponytail: Bool = true
    var kowalski: Bool = false

    static let `default` = MasterPromptConfig()
}

struct MasterPromptAnalysis {
    let intent: String
    let tokensBefore: Int
    let tokensAfter: Int
    let savedTokens: Int
    let savedPct: Double
    let compactTokens: Int
    let compactSavedPct: Double
    let appliedRules: [String]
    let rewritten: String
    let compactOnly: String
}

enum MasterPromptEngine {
    static func estTokens(_ s: String) -> Int {
        let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return 0 }
        return max(1, Int(ceil(Double(trimmed.count) / 3.8)))
    }

    private static func matchesWord(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    static func detectIntent(_ text: String) -> String {
        let hasList = text.contains("\n-") || text.contains("\n•") || text.contains("\n1.")
        if matchesWord(text, #"\b(handoff|passation)\b"#) { return "Handoff" }
        if !hasList && matchesWord(text, #"\breprise\b"#) && !matchesWord(text, #"\b(bug|ui|ux|plan|cr[ée]e\w*|logiciel|commercialis\w*)\b"#) { return "Handoff" }
        if matchesWord(text, #"\b(bug|erreur|fix|corrig\w*|cass[ée]\w*|crash|plant\w*|r[ée]par\w*|marche\s+pas|fonctionn\w*\s+pas)\b"#) { return "Correctif" }
        if matchesWord(text, #"\b(ui|ux|design|bouton|unslop|lisib\w*|contraste|logo|ic[ôo]ne|[ée]cran|interface|visuel\w*|mise en page)\b"#) { return "UI / UX" }
        if matchesWord(text, #"\b(audit|s[ée]curit\w*|revue|v[ée]rifi\w*|analys\w*)\b"#) { return "Audit" }
        if matchesWord(text, #"\b(commercialis\w*|vendre|vente|lancer|lancement|march[ée]|prix|tarif|mon[ée]tis\w*|client\w*|go[- ]to[- ]market|gtm|publi\w*|app store|mvp|produit)\b"#) { return "Produit / Lancement" }
        if matchesWord(text, #"\b(plan|architect\w*|structure|roadmap|feuille de route|strat[ée]gi\w*|priorit\w*)\b"#) { return "Architecture" }
        if matchesWord(text, #"\b(cr[ée]e\w*|ajoute\w*|impl[ée]ment\w*|build|pr[ée]par\w*|install\w*|finir|finalis\w*|terminer|achev\w*|avancer|travailler sur|logiciel|application|app|site|code|refactor\w*|d[ée]ploy\w*|migr\w*)\b"#) { return "Développement" }
        if hasList { return "Multi-chantiers" }
        return "Général"
    }

    // Caveman mode: strip weak articles/determiners/filler connectors outside code spans/paths
    private static let cavemanPatterns: [(String, String)] = [
        (#"(?i)\b(qui est|qui sont|c['’]est|il y a|est-ce que|ce que|cela va|ça va|that is|there is|in order to)\b\s*"#, ""),
        (#"(?i)\b(de la|de l['’]|des|du|au|aux|le|la|les|un|une|the|a|an)\b\s+"#, ""),
        (#"(?i)\bl['’]"#, ""),
    ]

    private static func applyCavemanLine(_ line: String) -> String {
        // Protect backtick code spans and file paths
        let tokens = line.components(separatedBy: "`")
        var out: [String] = []
        for (idx, chunk) in tokens.enumerated() {
            if idx % 2 == 1 {
                out.append("`\(chunk)`")
                continue
            }
            var seg = chunk
            for (pat, repl) in cavemanPatterns {
                seg = seg.replacingOccurrences(of: pat, with: repl, options: .regularExpression)
            }
            out.append(seg)
        }
        return out.joined()
            .components(separatedBy: .whitespaces)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    // Legacy 2023 anti-patterns that hurt modern reasoning models (OpenAI Reasoning Guide)
    // Scoped strictly to the introductory clause (stops at comma/semicolon/newline) so task text is never eaten.
    private static let legacyAntiPatterns: [String] = [
        #"(?i)\b(tu es un expert mondial(?: en [^,.;:\n]+)?)[,.;:\s]*"#,
        #"(?i)\b(tu es un expert(?: en [^,.;:\n]+)?)[,.;:\s]*"#,
        #"(?i)\b(agis comme un [^,.;:\n]+)[,.;:\s]*"#,
        #"(?i)\b(act as an? [^,.;:\n]+expert[^,.;:\n]*)[,.;:\s]*"#,
        #"(?i)\b(pense étape par étape|réfléchis étape par étape|think step by step|prends une grande inspiration|take a deep breath)(?:\s+et\b)?[,.;:!?\s]*"#,
        #"(?i)\b(sois extrêmement précis et rigoureux|ne fais aucune erreur)[,.;:!?\s]*"#,
    ]

    // Conversational noise & filler (Anthropic Attention Budget / Karpathy Signal-to-Noise)
    private static let fillerPatterns: [String] = [
        #"(?i)^(bonjour|bonsoir|salut|coucou|hello|hi|hey|ok|bon|alors)[,!.\s]+"#,
        #"(?i)\b(s['’]il te pla[îi]t|s['’]il vous pla[îi]t|stp|svp|please)\b[,.;:!?\s]*"#,
        #"(?i)\b(j['’]aimerais vraiment que tu puisses|j['’]aimerais que tu puisses|j['’]aimerais bien que tu|j['’]aimerais bien pouvoir|j['’]aimerais pouvoir|j['’]aimerais bien|j['’]aimerais|je souhaiterais? bien pouvoir|je souhaiterais? pouvoir|je souhaiterais? que tu|je souhaiterais? bien|je souhaiterais?|je souhaite pouvoir|je souhaite que tu|je souhaite|je voudrais bien pouvoir|je voudrais pouvoir|je voudrais que tu puisses|je voudrais que tu|je voudrais|je veux pouvoir|je veux que tu|je veux|j['’]ai envie de|on aimerait pouvoir|on voudrait pouvoir|est-ce que tu pourrais|est-ce que tu peux|peux-tu s['’]il te pla[îi]t|peux-tu|pourrais-tu|il faudrait que tu|il faudrait pouvoir|fais en sorte que|fais en sorte de)\b\s*"#,
        #"(?i)\b(can you please|could you please|i would really like (?:you )?to(?: be able to)?|i would like (?:you )?to(?: be able to)?|i['’]d like (?:you )?to(?: be able to)?|i want (?:you )?to(?: be able to)?(?: please)?|please make sure to)\b\s*"#,
        #"(?i)\b(n['’]h[ée]site pas [àa]|si possible|quand tu as le temps|merci d['’]avance|merci beaucoup|thanks in advance|thank you very much)\b[,.;:!?\s]*"#,
        #"(?i)\b([àa] pr[ée]sent|en fait|du coup|au final|vraiment|absolument|tout simplement|franchement|honn[êe]tement|enfin|de plus|[ée]galement|aussi)\b[,;\s]*"#,
    ]

    private static let compressReplacements: [(String, String)] = [
        (#"(?i)\bqui doit [êe]tre utilisable sur\b"#, "compatible"),
        (#"(?i)\b(afin de pouvoir|afin de|dans le but de|dans l['’]optique de|pour pouvoir)\b"#, "pour"),
        (#"(?i)\bafin d['’]"#, "pour "),
        (#"(?i)\bmettre [àa] jour\b"#, "MAJ"),
        (#"(?i)\b(par rapport [àa]|au niveau de|en ce qui concerne|pour ce qui est de)\b"#, "sur"),
        (#"\.{2,}"#, "."),
        (#"!{2,}"#, "!"),
        (#"\?{2,}"#, "?"),
    ]

    private static let allowedAcronyms: Set<String> = [
        "API", "SQL", "UI", "UX", "RTK", "SDE", "JSON", "CSS", "HTML", "CLI",
        "MCP", "AST", "PDF", "URL", "HTTP", "HTTPS", "SSH", "GO", "CI", "CD",
        "PR", "LLM", "RAM", "CPU", "OK", "TVA", "AVS", "LPP", "USAM", "DMG"
    ]

    static func analyzeAndRewrite(_ raw: String, config: MasterPromptConfig = .default) -> MasterPromptAnalysis {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return MasterPromptAnalysis(
                intent: "Général", tokensBefore: 0, tokensAfter: 0,
                savedTokens: 0, savedPct: 0, compactTokens: 0, compactSavedPct: 0,
                appliedRules: [], rewritten: "", compactOnly: ""
            )
        }

        let tokensBefore = estTokens(trimmed)
        let intent = detectIntent(trimmed)
        var rules: [String] = []
        var working = trimmed

        // 1. Remove legacy reasoning anti-patterns (OpenAI Reasoning Guide)
        var removedAntiPattern = false
        for pat in legacyAntiPatterns {
            let next = working.replacingOccurrences(of: pat, with: "", options: .regularExpression)
            if next != working {
                removedAntiPattern = true
                working = next
            }
        }
        if removedAntiPattern { rules.append("Anti-patterns retirés") }

        // 2. Remove conversational filler & compress verbose phrasing (Anthropic Attention Budget)
        var removedFiller = false
        for pat in fillerPatterns {
            let next = working.replacingOccurrences(of: pat, with: "", options: .regularExpression)
            if next != working {
                removedFiller = true
                working = next
            }
        }
        for (pat, repl) in compressReplacements {
            let next = working.replacingOccurrences(of: pat, with: repl, options: .regularExpression)
            if next != working {
                removedFiller = true
                working = next
            }
        }
        if removedFiller { rules.append("Bruit retiré") }

        // 3. Calm aggressive ALL-CAPS shouting (OpenAI Goldilocks Zone)
        let words = working.components(separatedBy: .whitespaces)
        var calmedCaps = false
        let normalizedWords = words.map { w -> String in
            let letters = w.filter { $0.isLetter }
            if letters.count >= 4 && letters == letters.uppercased() && !allowedAcronyms.contains(letters) {
                calmedCaps = true
                return w.lowercased()
            }
            return w
        }
        if calmedCaps {
            working = normalizedWords.joined(separator: " ")
            rules.append("Ton calibré")
        }

        // 4. Deduplicate lines & collapse whitespace (Context Rot prevention)
        var seen = Set<String>()
        var cleanLines: [String] = []
        var removedDup = false
        for rawLine in working.components(separatedBy: .newlines) {
            let line = rawLine
                .components(separatedBy: .whitespaces)
                .filter { !$0.isEmpty }
                .joined(separator: " ")
                .trimmingCharacters(in: CharacterSet(charactersIn: " ,;"))
            if line.isEmpty { continue }
            let key = line.lowercased()
            if seen.contains(key) {
                removedDup = true
            } else {
                seen.insert(key)
                cleanLines.append(line)
            }
        }
        if removedDup { rules.append("Doublons supprimés") }

        let processedLines = (config.caveman || config.mode == .caveman) ? cleanLines.map { applyCavemanLine($0) }.filter { !$0.isEmpty } : cleanLines
        if (config.caveman || config.mode == .caveman) && processedLines != cleanLines {
            rules.append("Caveman")
        }

        let rawCompact = processedLines.joined(separator: "\n")
        let compactOnly = rawCompact.isEmpty || estTokens(rawCompact) > tokensBefore ? trimmed : rawCompact

        // 5. Persistent Hard Rules (optional) or Structured Brief (replaces retired prompt-master)
        let lower = compactOnly.lowercased()
        let hasExplicitDiscipline = lower.contains("karpathy") || lower.contains("pocock") || lower.contains("ponytail")
            || lower.contains("kowalski") || lower.contains("optimum-frontier")

        var rewritten = compactOnly
        if config.mode == .structured {
            rewritten = structuredBrief(compactOnly: compactOnly, intent: intent, config: config)
            rules.append("Brief structuré")
        } else if processedLines.count >= 3 {
            let head = processedLines[0]
            let capped = head.prefix(1).uppercased() + head.dropFirst()
            let rest = processedLines.dropFirst().map { $0.hasPrefix("-") ? $0 : "- \($0)" }.joined(separator: "\n")
            rewritten = "\(capped)\n\(rest)"
            rules.append("Structure concise")
        } else if let first = processedLines.first, !first.isEmpty {
            let capped = first.prefix(1).uppercased() + first.dropFirst()
            rewritten = processedLines.count == 2 ? "\(capped)\n\(processedLines[1])" : capped
        }

        // Inject persistent hard rules (compact 1-line) only when long prompt or Caveman mode
        let isActionable = config.mode != .structured && tokensBefore >= 60 && intent != "Général"
        if !hasExplicitDiscipline && isActionable {
            var parts: [String] = []
            if config.optimumFrontier { parts.append("OF (faits≠hypothèses, 0 push/install/coût sans GO)") }
            if config.karpathy { parts.append("Karpathy (hypothèses, patch minimal)") }
            if config.pocock { parts.append("Pocock (reproduire→test→preuve)") }
            if config.ponytail { parts.append("Ponytail (minimum complet)") }
            if config.kowalski || intent == "UI / UX" { parts.append("Kowalski (UI sobre, contraste, capture)") }
            if config.caveman || config.mode == .caveman { parts.append("Sortie caveman (0 blabla, faits+code)") }

            if !parts.isEmpty {
                rewritten += "\nRègles : " + parts.joined(separator: " · ") + "."
                rules.append("Règles dures (\(parts.count))")
            }
        }

        if config.mode != .structured && (rewritten.isEmpty || estTokens(rewritten) > tokensBefore) {
            rewritten = trimmed
            rules = ["Déjà optimal"]
        }
        if rules.isEmpty { rules.append("Déjà optimal") }

        let tokensAfter = estTokens(rewritten)
        let savedTokens = tokensBefore - tokensAfter
        let savedPct = tokensBefore > 0 ? (Double(savedTokens) / Double(tokensBefore)) * 100.0 : 0.0

        let compactToks = estTokens(compactOnly)
        let compactPct = tokensBefore > 0 ? (Double(tokensBefore - compactToks) / Double(tokensBefore)) * 100.0 : 0.0

        return MasterPromptAnalysis(
            intent: intent,
            tokensBefore: tokensBefore,
            tokensAfter: tokensAfter,
            savedTokens: savedTokens,
            savedPct: savedPct,
            compactTokens: compactToks,
            compactSavedPct: compactPct,
            appliedRules: rules,
            rewritten: rewritten,
            compactOnly: compactOnly
        )
    }

    static func structuredBrief(compactOnly: String, intent: String, config: MasterPromptConfig) -> String {
        let trimmed = compactOnly.trimmingCharacters(in: .whitespacesAndNewlines)
        let goal = trimmed.isEmpty ? "" : (trimmed.prefix(1).uppercased() + trimmed.dropFirst())
        let proof: String = {
            switch intent {
            case "Correctif": return "Reproduire → patch minimal → test ciblé PASS + avant/après."
            case "UI / UX": return "Contraste lisible, zéro surcharge, responsive et capture."
            case "Audit": return "Constats prouvés (fichier:ligne), risques classés, verdict PASS/RÉSERVES/FAIL."
            case "Architecture": return "Options comparées, risques, choix recommandé et étapes bornées."
            case "Handoff": return "Dépôt, branche, SHA, changements, preuves, limites et prochaine action."
            case "Produit / Lancement": return "Cible, offre, canal prioritaire, métrique et risques."
            case "Développement": return "Implémentation minimale complète, tests ciblés PASS et diff propre."
            case "Multi-chantiers": return "Ordre de priorité avec preuve courte par point."
            default: return "Résultat vérifiable, hypothèses explicites et limites restantes."
            }
        }()
        var extras: [String] = []
        if config.karpathy { extras.append("Karpathy") }
        if config.pocock { extras.append("Pocock") }
        if config.ponytail { extras.append("Ponytail") }
        if config.kowalski || intent == "UI / UX" { extras.append("Kowalski") }
        let suffix = extras.isEmpty ? "" : " · " + extras.joined(separator: "/")
        return """
        Objectif (\(intent)) : \(goal)
        Contraintes : Préserver l’existant · zéro push/install/coût sans GO\(suffix).
        Preuve : \(proof)
        """
    }

    static func compactSessionText(_ raw: String, maxLines: Int = 14) -> (text: String, before: Int, after: Int, savedPct: Double) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return ("", 0, 0, 0) }
        let before = estTokens(trimmed)
        let rawLines = trimmed.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        var seen = Set<String>()
        var priority: [String] = []
        var other: [String] = []
        var code: [String] = []
        var inCode = false
        let keyPat = #"(/[\w./-]+|`[^`]+`|\b\d+(?:[.,]\d+)?\s*(?:%|€|\$|CHF|tok|ms|s|Go|MB|GB)\b|\b(?:erreur|bug|fail|pass|ok|bloqu\w*|todo|reste|objectif|contrainte|preuve|sha|commit|branche|décision|action)\b)"#
        let noisePat = #"^(?:bonjour|bonsoir|salut|coucou|merci|hello|hi|hey|ok|parfait|super|d['’]accord|compris|entendu|bien sûr|voici)[\s,!.:]*$"#
        for line in rawLines {
            if line.hasPrefix("```") {
                inCode.toggle()
                code.append(line)
                continue
            }
            if inCode {
                if code.count < 12 { code.append(String(line.prefix(140))) }
                continue
            }
            if matchesWord(line, noisePat) { continue }
            var norm = line
            for pat in fillerPatterns { norm = norm.replacingOccurrences(of: pat, with: "", options: .regularExpression) }
            for (pat, repl) in compressReplacements { norm = norm.replacingOccurrences(of: pat, with: repl, options: .regularExpression) }
            norm = norm.components(separatedBy: .whitespaces).filter { !$0.isEmpty }.joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " ,;"))
            guard norm.count >= 3 else { continue }
            let key = norm.lowercased()
            if seen.contains(key) { continue }
            seen.insert(key)
            if matchesWord(norm, keyPat) { priority.append(norm) } else { other.append(norm) }
        }
        var selected: [String] = []
        for item in priority + other {
            if selected.count >= maxLines { break }
            selected.append(item.hasPrefix("-") ? item : "- \(item)")
        }
        if !code.isEmpty { selected.append(contentsOf: code.prefix(12)) }
        var out = selected.isEmpty ? trimmed : "Contexte compacté :\n" + selected.joined(separator: "\n")
        if estTokens(out) > before && !selected.isEmpty {
            let plain = selected.map { $0.hasPrefix("- ") ? String($0.dropFirst(2)) : $0 }.joined(separator: "\n")
            out = estTokens(plain) <= before ? plain : trimmed
        }
        let after = estTokens(out)
        let saved = max(0, before - after)
        let pct = before > 0 ? (Double(saved) / Double(before)) * 100.0 : 0.0
        return (out, before, after, pct)
    }

    static func handoffPrompt(provider: String, window: String, remainingPct: Double) -> String {
        """
        Prépare un handoff concis avant changement de fournisseur (\(provider) \(window) : \(String(format: "%.0f", remainingPct))% restant) :
        1. Objectif en cours, dépôt/branche et dernier état vérifié
        2. Changements faits, preuves obtenues et blocages restants
        3. Prochaine action exacte prête à reprendre sur un autre fournisseur
        """
    }
}

// MARK: - Adaptive Liquid Glass Surface & Theme (Passe-partout Light & Dark)

enum AppearanceMode: String, CaseIterable {
    case auto = "auto"
    case light = "light"
    case dark = "dark"

    var label: String {
        switch self {
        case .auto: return "Auto"
        case .light: return "Clair"
        case .dark: return "Sombre"
        }
    }

    var icon: String {
        switch self {
        case .auto: return "circle.lefthalf.filled"
        case .light: return "sun.max"
        case .dark: return "moon"
        }
    }

    var next: AppearanceMode {
        switch self {
        case .auto: return .light
        case .light: return .dark
        case .dark: return .auto
        }
    }

    var swiftUIScheme: ColorScheme? {
        switch self {
        case .auto: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var nsAppearance: NSAppearance? {
        switch self {
        case .auto: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
}

struct VisualEffectBlur: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .popover
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.isEmphasized = false
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = .active
    }
}

struct LiquidGlassBackdrop: View {
    var cornerRadius: CGFloat
    var isDark: Bool
    var alertStroke: Color? = nil

    var body: some View {
        ZStack {
            // Native macOS behind-window vibrancy (adapts automatically to Light & Dark)
            VisualEffectBlur(material: isDark ? .hudWindow : .popover, blendingMode: .behindWindow)

            // Frosted optical body tint for legibility over any wallpaper or app
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(isDark ? Color(red: 0.08, green: 0.09, blue: 0.11).opacity(0.46) : Color.white.opacity(0.46))

            // Liquid Glass specular refraction sheen (top-lit, subtle)
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: Color.white.opacity(isDark ? 0.15 : 0.60), location: 0.0),
                            .init(color: Color.white.opacity(isDark ? 0.03 : 0.14), location: 0.38),
                            .init(color: Color.clear, location: 0.72),
                            .init(color: Color.white.opacity(isDark ? 0.05 : 0.22), location: 1.0),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            // Specular Liquid Glass rim (bright top catch-light fading into soft edge)
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(
                    alertStroke != nil
                        ? LinearGradient(colors: [alertStroke!.opacity(0.75), alertStroke!.opacity(0.45)], startPoint: .topLeading, endPoint: .bottomTrailing)
                        : LinearGradient(
                            colors: isDark
                                ? [Color.white.opacity(0.32), Color.white.opacity(0.10), Color.white.opacity(0.18)]
                                : [Color.white.opacity(0.92), Color.black.opacity(0.10), Color.white.opacity(0.55)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                    lineWidth: 1
                )
        )
    }
}

struct UCTheme {
    let isDark: Bool

    init(isDark: Bool) {
        self.isDark = isDark
    }

    var card: Color { isDark ? Color.white.opacity(0.08) : Color.white.opacity(0.54) }
    var cardActive: Color { isDark ? Color.white.opacity(0.14) : Color.white.opacity(0.78) }
    var inputBg: Color { isDark ? Color.black.opacity(0.28) : Color.white.opacity(0.62) }
    var chipBg: Color { isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.06) }
    var chipBgStrong: Color { isDark ? Color.white.opacity(0.16) : Color.black.opacity(0.10) }
    var border: Color { isDark ? Color.white.opacity(0.16) : Color.black.opacity(0.12) }
    var borderSubtle: Color { isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.08) }
    var textPrimary: Color { isDark ? Color(red: 0.96, green: 0.97, blue: 0.98) : Color(red: 0.08, green: 0.09, blue: 0.12) }
    var textSecondary: Color { isDark ? Color(red: 0.72, green: 0.75, blue: 0.80) : Color(red: 0.26, green: 0.29, blue: 0.35) }
    var textMuted: Color { isDark ? Color(red: 0.55, green: 0.58, blue: 0.64) : Color(red: 0.39, green: 0.43, blue: 0.50) }
    var emerald: Color { isDark ? Color(red: 0.24, green: 0.84, blue: 0.58) : Color(red: 0.05, green: 0.50, blue: 0.28) }
    var amber: Color { isDark ? Color(red: 0.96, green: 0.68, blue: 0.22) : Color(red: 0.72, green: 0.35, blue: 0.02) }
    var crimson: Color { isDark ? Color(red: 0.95, green: 0.34, blue: 0.36) : Color(red: 0.78, green: 0.12, blue: 0.14) }
    var neutralButton: Color { isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.08) }
    var primaryActionBg: Color { isDark ? Color(red: 0.95, green: 0.96, blue: 0.98) : Color(red: 0.10, green: 0.11, blue: 0.14) }
    var primaryActionFg: Color { isDark ? Color(red: 0.07, green: 0.08, blue: 0.10) : Color.white }
    var trackBg: Color { isDark ? Color.white.opacity(0.12) : Color.black.opacity(0.10) }
}

// MARK: - ViewModel

final class UsageControlVM: ObservableObject {
    @Published var snapshot: SnapshotV4?
    @Published var drawerOpen: Bool = false
    @Published var selectedTab: Int = 0 // 0: Master Prompt, 1: Fournisseurs, 2: Économies, 3: Skills
    @Published var targetAppName: String = UserDefaults.standard.string(forKey: "uc_target_app") ?? "Auto (IA)"
    @Published var activeHostAppName: String = "OpenBot"
    @Published var pinnedEverywhere: Bool = UserDefaults.standard.bool(forKey: "uc_pinned_everywhere")
    @Published var appearanceMode: AppearanceMode = AppearanceMode(rawValue: UserDefaults.standard.string(forKey: "uc_appearance_mode") ?? "auto") ?? .auto
    @Published var draftPrompt: String = ""
    @Published var promptFeedback: String = ""
    @Published var skillSearch: String = ""
    @Published var isBusy: Bool = false
    @Published var hasAccessibility: Bool = AXIsProcessTrusted()

    // Persistent Master Prompt mode & rules (0 AI cost, saved in UserDefaults)
    @Published var mpMode: MasterPromptMode = MasterPromptMode(rawValue: UserDefaults.standard.string(forKey: "uc_mp_mode") ?? "compact") ?? .compact {
        didSet {
            UserDefaults.standard.set(mpMode.rawValue, forKey: "uc_mp_mode")
            mpCaveman = (mpMode == .caveman)
        }
    }
    @Published var mpCaveman: Bool = UserDefaults.standard.bool(forKey: "uc_mp_caveman") {
        didSet { UserDefaults.standard.set(mpCaveman, forKey: "uc_mp_caveman") }
    }
    @Published var mpOptimumFrontier: Bool = (UserDefaults.standard.object(forKey: "uc_mp_of") as? Bool) ?? true {
        didSet { UserDefaults.standard.set(mpOptimumFrontier, forKey: "uc_mp_of") }
    }
    @Published var mpKarpathy: Bool = (UserDefaults.standard.object(forKey: "uc_mp_karpathy") as? Bool) ?? true {
        didSet { UserDefaults.standard.set(mpKarpathy, forKey: "uc_mp_karpathy") }
    }
    @Published var mpPocock: Bool = (UserDefaults.standard.object(forKey: "uc_mp_pocock") as? Bool) ?? true {
        didSet { UserDefaults.standard.set(mpPocock, forKey: "uc_mp_pocock") }
    }
    @Published var mpPonytail: Bool = (UserDefaults.standard.object(forKey: "uc_mp_ponytail") as? Bool) ?? true {
        didSet { UserDefaults.standard.set(mpPonytail, forKey: "uc_mp_ponytail") }
    }
    @Published var mpKowalski: Bool = UserDefaults.standard.bool(forKey: "uc_mp_kowalski") {
        didSet { UserDefaults.standard.set(mpKowalski, forKey: "uc_mp_kowalski") }
    }

    var onToggleDrawer: (() -> Void)?
    var onSelectTargetApp: ((String) -> Void)?
    var onSelectProvider: ((String) -> Void)?
    var onTogglePin: (() -> Void)?
    var onSetAppearance: ((AppearanceMode) -> Void)?
    var onNudge: ((CGFloat) -> Void)?
    var onResetPosition: (() -> Void)?
    var onRefresh: (() -> Void)?
    var onToggleSkill: ((String) -> Void)?
    var onSendToTargetApp: ((String, Bool) -> Void)?
    var canCompactHost: Bool {
        let host = targetAppName == "Auto (IA)" || targetAppName == "App active" ? activeHostAppName : targetAppName
        return ["Codex", "T3 Code", "OpenBot", "Claude", "Cursor"].contains(host)
    }
    var onRecordPromptStat: ((Int, Int, String) -> Void)?
    var onRequestAccessibility: (() -> Void)?

    var activeProvider: SnapshotV4.ProviderInfo? {
        if let list = snapshot?.providers {
            if let act = list.first(where: { $0.is_active == true }) { return act }
            return list.first
        }
        return nil
    }

    /// Red alert ONLY if the currently active provider is under threshold!
    var activeLowAlert: SnapshotV4.AlertItem? {
        snapshot?.alerts?.first(where: { $0.is_active_provider == true })
    }

    /// Count of OTHER (non-active) providers that are low
    var otherLowAlertsCount: Int {
        snapshot?.alerts?.filter { $0.is_active_provider != true }.count ?? 0
    }

    var activeCompactAlert: SnapshotV4.CompactAlert? {
        snapshot?.compact_alerts?.first(where: { $0.is_active_provider == true })
    }

    var hasSkills: Bool {
        true
    }

    var analysis: MasterPromptAnalysis {
        let cfg = MasterPromptConfig(
            mode: mpMode,
            caveman: mpCaveman || mpMode == .caveman,
            optimumFrontier: mpOptimumFrontier,
            karpathy: mpKarpathy,
            pocock: mpPocock,
            ponytail: mpPonytail,
            kowalski: mpKowalski
        )
        return MasterPromptEngine.analyzeAndRewrite(draftPrompt, config: cfg)
    }

    var gpuShortLabel: String? {
        guard let g = snapshot?.gpu, g.available == true else { return nil }
        if let u = g.utilization_pct { return "GPU \(Int(round(u)))%" }
        return nil
    }

    var speedShortLabel: String? {
        if let s = snapshot?.speed?.tok_per_sec ?? activeProvider?.tok_per_sec {
            return "\(Int(round(s))) t/s"
        }
        return nil
    }

    func formatK(_ n: Int) -> String {
        if n >= 1_000_000 { return String(format: "%.2fM", Double(n) / 1_000_000.0) }
        if n >= 1_000 { return String(format: "%.1fk", Double(n) / 1_000.0) }
        return "\(n)"
    }
}

// MARK: - Compact Floating Bar View (580 x 40 — Single Crisp Line, Unslop)


// MARK: - Official Provider Logos (Bundled local Retina PNGs, dark/light aware, zero network)

struct ProviderLogoView: View {
    let providerId: String
    var isDark: Bool = true
    var size: CGFloat = 20

    private var assetFilename: String? {
        let key = providerId.lowercased()
        if key.contains("gemini") || key.contains("antigravity") || key == "agy" {
            return "antigravity.png"
        } else if key.contains("claude") || key.contains("anthropic") {
            return "claude.png"
        } else if key.contains("openai") || key.contains("gpt") || key.contains("codex") {
            return isDark ? "openai-dark.png" : "openai-light.png"
        } else if key.contains("opencode") {
            return isDark ? "opencode-dark.png" : "opencode-light.png"
        } else if key.contains("openbot") {
            return "openbot.png"
        } else if key.contains("cursor") {
            return isDark ? "cursor-dark.png" : "cursor-light.png"
        } else if key.contains("copilot") {
            return isDark ? "copilot-dark.png" : "copilot-light.png"
        } else if key.contains("windsurf") {
            return isDark ? "windsurf-dark.png" : "windsurf-light.png"
        }
        return nil
    }

    private func loadLogoImage() -> NSImage? {
        guard let fname = assetFilename else { return nil }
        if let res = Bundle.main.resourceURL?.appendingPathComponent("providers").appendingPathComponent(fname),
           let img = NSImage(contentsOf: res) {
            return img
        }
        let devPath = Bundle.main.bundleURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("assets/providers")
            .appendingPathComponent(fname)
        return NSImage(contentsOf: devPath)
    }

    var body: some View {
        if let img = loadLogoImage() {
            Image(nsImage: img)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
        } else {
            let ch = String(providerId.prefix(1)).uppercased()
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                    .fill(Color.gray.opacity(0.25))
                Text(ch.isEmpty ? "A" : ch)
                    .font(.system(size: size * 0.50, weight: .bold, design: .rounded))
                    .foregroundColor(isDark ? .white : .black)
            }
            .frame(width: size, height: size)
        }
    }
}

struct CompactBarView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var vm: UsageControlVM
    var onDragDelta: (CGFloat, CGFloat) -> Void
    var onShowAnchorMenu: () -> Void
    var onShowProviderMenu: () -> Void

    @State private var lastDragScreen: NSPoint? = nil

    private var isDark: Bool {
        switch vm.appearanceMode {
        case .dark: return true
        case .light: return false
        case .auto: return colorScheme == .dark
        }
    }

    private var theme: UCTheme { UCTheme(isDark: isDark) }

    private var activeShortName: String {
        guard let p = vm.activeProvider else { return "Aucun" }
        return p.name
            .replacingOccurrences(of: "Google · ", with: "")
            .replacingOccurrences(of: "Anthropic · ", with: "")
            .replacingOccurrences(of: " (AGY)", with: "")
    }

    private var activeMetricPill: (value: String, detail: String?) {
        guard let p = vm.activeProvider else { return ("—", nil) }
        if let alert = vm.activeLowAlert {
            return ("\(Int(round(alert.remaining_pct ?? 0))) %", alert.window ?? "5h")
        }
        if let qWin = p.windows?.first(where: { $0.is_quota == true }), let rem = qWin.remaining_pct {
            return ("\(Int(round(rem))) %", qWin.label)
        }
        if let ctx = p.context_pct {
            return ("\(Int(round(ctx))) %", "Ctx")
        }
        if let sessWin = p.windows?.first(where: { ($0.sessions ?? 0) > 0 }), let count = sessWin.sessions {
            return ("\(count) sess", sessWin.label)
        }
        return ("Actif", nil)
    }

    private var activeStatusColor: Color {
        if vm.activeLowAlert != nil { return theme.crimson }
        if let p = vm.activeProvider {
            if let qWin = p.windows?.first(where: { $0.is_quota == true }), let rem = qWin.remaining_pct {
                if rem <= 10 { return theme.crimson }
                if rem <= 25 { return theme.amber }
            }
            if let ctx = p.context_pct, ctx >= 75 { return theme.amber }
        }
        return theme.emerald
    }

    private var savingsLabel: String {
        let saved = vm.snapshot?.savings?.total_saved_tokens ?? 0
        let pct = vm.snapshot?.savings?.total_saved_pct ?? 0
        if saved <= 0 { return "0 tok" }
        return "-\(Int(round(pct))) % · \(vm.formatK(saved))"
    }

    var body: some View {
        let t = theme
        let metric = activeMetricPill
        let statusCol = activeStatusColor
        HStack(spacing: 10) {
            // 1. HERO: Official Active Provider Logo + Name + Dominant Remaining Quota Pill
            Button(action: onShowProviderMenu) {
                HStack(spacing: 7) {
                    ProviderLogoView(providerId: vm.activeProvider?.id ?? "gemini", isDark: isDark, size: 20)
                    Text(activeShortName)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(t.textPrimary)
                        .lineLimit(1)
                        .fixedSize()
                    HStack(spacing: 3) {
                        Text(metric.value)
                            .font(.system(size: 12, weight: .bold).monospacedDigit())
                            .foregroundColor(statusCol)
                        if let det = metric.detail {
                            Text(det)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(statusCol.opacity(0.78))
                        }
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2.5)
                    .background(statusCol.opacity(isDark ? 0.16 : 0.12))
                    .clipShape(Capsule())
                    .fixedSize()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundColor(t.textMuted)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Fournisseur IA en cours (cliquer pour changer ou laisser en Auto)")

            // Red Handoff button ONLY when the active provider is <= 10%
            if let alert = vm.activeLowAlert {
                Button(action: {
                    let hp = MasterPromptEngine.handoffPrompt(
                        provider: alert.provider ?? "Fournisseur",
                        window: alert.window ?? "5h",
                        remainingPct: alert.remaining_pct ?? 0
                    )
                    vm.onSendToTargetApp?(hp, false)
                    vm.promptFeedback = "Prompt Handoff prêt."
                }) {
                    Text("Handoff")
                        .font(.system(size: 10.5, weight: .semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(t.crimson)
                        .foregroundColor(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .fixedSize()
                }
                .buttonStyle(.plain)
            } else if vm.canCompactHost || vm.activeCompactAlert != nil {
                Button(action: {
                    vm.onSendToTargetApp?("/compact", vm.canCompactHost)
                }) {
                    Text(vm.activeCompactAlert == nil ? "Compacter" : "Compacter !")
                        .font(.system(size: 10.5, weight: .semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(t.amber.opacity(0.18))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(t.amber.opacity(0.50), lineWidth: 0.8))
                        .foregroundColor(t.amber)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .fixedSize()
                }
                .buttonStyle(.plain)
            } else if vm.otherLowAlertsCount > 0 {
                // Subtle non-intrusive indicator if another idle provider is low
                Button(action: {
                    vm.selectedTab = 1
                    if !vm.drawerOpen { vm.onToggleDrawer?() }
                }) {
                    Text("\(vm.otherLowAlertsCount) bas")
                        .font(.system(size: 10, weight: .medium).monospacedDigit())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(t.chipBg)
                        .foregroundColor(t.textSecondary)
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                        .fixedSize()
                }
                .buttonStyle(.plain)
                .help("Un autre fournisseur non actif a un quota bas")
            }

            Rectangle()
                .fill(t.border)
                .frame(width: 1, height: 16)

            // 2. Plain-language Token Savings + Live GPU / Speed
            Button(action: {
                vm.selectedTab = 2
                if !vm.drawerOpen { vm.onToggleDrawer?() }
            }) {
                Text(savingsLabel)
                    .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                    .foregroundColor(t.textSecondary)
                    .lineLimit(1)
                    .fixedSize()
            }
            .buttonStyle(.plain)
            .help("Voir le détail réel des tokens économisés")

            if let gpuLbl = vm.gpuShortLabel {
                Button(action: {
                    vm.selectedTab = 1
                    if !vm.drawerOpen { vm.onToggleDrawer?() }
                }) {
                    Text(gpuLbl)
                        .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(t.chipBg)
                        .foregroundColor(t.textSecondary)
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                        .fixedSize()
                }
                .buttonStyle(.plain)
                .help("Utilisation GPU locale (réel)")
            }

            if let spLbl = vm.speedShortLabel {
                Text(spLbl)
                    .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                    .foregroundColor(t.emerald)
                    .lineLimit(1)
                    .fixedSize()
                    .help("Vitesse de génération mesurée (tokens/s)")
            }

            Spacer(minLength: 4)

            if vm.canCompactHost && vm.activeLowAlert != nil {
                Button("Compacter") { vm.onSendToTargetApp?("/compact", true) }
                    .buttonStyle(.plain)
                    .font(.system(size: 10.5, weight: .semibold))
            }

            // 3. Host Anchor App selector
            Button(action: onShowAnchorMenu) {
                HStack(spacing: 4) {
                    Image(systemName: "macwindow")
                        .font(.system(size: 10))
                        .foregroundColor(t.textMuted)
                    Text(vm.targetAppName == "Auto (IA)" ? vm.activeHostAppName : vm.targetAppName)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(t.textSecondary)
                        .lineLimit(1)
                        .fixedSize()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundColor(t.textMuted)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(t.chipBg)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("App d’ancrage de la barre")

            // 4. Monochrome Expand / Collapse Toggle
            Button(action: { vm.onToggleDrawer?() }) {
                Image(systemName: vm.drawerOpen ? "chevron.down" : "slider.horizontal.3")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(t.textPrimary)
                    .frame(width: 26, height: 26)
                    .background(vm.drawerOpen ? t.chipBgStrong : t.chipBg)
                    .overlay(RoundedRectangle(cornerRadius: 7).stroke(t.border, lineWidth: 0.8))
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("Ouvrir / fermer Usage-control")
        }
        .padding(.horizontal, 12)
        .frame(height: 40)
        .background(
            LiquidGlassBackdrop(
                cornerRadius: 11,
                isDark: isDark,
                alertStroke: vm.activeLowAlert != nil ? t.crimson : nil
            )
        )
        .preferredColorScheme(vm.appearanceMode.swiftUIScheme)
        .gesture(
            DragGesture(minimumDistance: 6)
                .onChanged { _ in
                    let cur = NSEvent.mouseLocation
                    if let prev = lastDragScreen {
                        let dx = cur.x - prev.x
                        let dy = cur.y - prev.y
                        if abs(dx) < 120 && abs(dy) < 120 {
                            onDragDelta(dx, dy)
                        }
                    }
                    lastDragScreen = cur
                }
                .onEnded { _ in lastDragScreen = nil }
        )
    }
}

// MARK: - Expanded Cockpit Drawer View (580 x 476 — Adaptive Liquid Glass)

struct CockpitDrawerView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var vm: UsageControlVM
    @State private var showPreview: Bool = true
    @State private var copiedInstallId: String? = nil

    private var isDark: Bool {
        switch vm.appearanceMode {
        case .dark: return true
        case .light: return false
        case .auto: return colorScheme == .dark
        }
    }

    private var t: UCTheme { UCTheme(isDark: isDark) }

    private var visibleTabs: [(Int, String)] {
        var list = [
            (0, "Master Prompt"),
            (1, "Fournisseurs"),
            (2, "Économies"),
        ]
        if vm.hasSkills { list.append((3, "Skills")) }
        return list
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header with clear hierarchy: Title + Active Provider badge
            HStack(spacing: 8) {
                Text("Usage-control")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(t.textPrimary)
                if let act = vm.activeProvider {
                    HStack(spacing: 5) {
                        ProviderLogoView(providerId: act.id, isDark: isDark, size: 14)
                        Text(act.name.replacingOccurrences(of: "Google · ", with: "").replacingOccurrences(of: "Anthropic · ", with: ""))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(t.textSecondary)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(t.chipBg)
                    .clipShape(Capsule())
                }
                Spacer()
                Button(action: { vm.onSetAppearance?(vm.appearanceMode.next) }) {
                    HStack(spacing: 4) {
                        Image(systemName: vm.appearanceMode.icon)
                            .font(.system(size: 10.5, weight: .medium))
                        Text(vm.appearanceMode.label)
                            .font(.system(size: 10.5, weight: .medium))
                    }
                    .foregroundColor(t.textSecondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3.5)
                    .background(t.chipBg)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
                .help("Apparence Liquid Glass : Auto (suit macOS) / Clair / Sombre")

                Button(action: { vm.onRefresh?() }) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(t.textSecondary)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .help("Actualiser les mesures")
                Button(action: { vm.onToggleDrawer?() }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(t.textSecondary)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 8)

            // Clean segmented pill tabs
            HStack(spacing: 4) {
                ForEach(visibleTabs, id: \.0) { idx, title in
                    let sel = vm.selectedTab == idx
                    Button(action: { vm.selectedTab = idx }) {
                        Text(title)
                            .font(.system(size: 11.5, weight: sel ? .semibold : .medium))
                            .foregroundColor(sel ? t.textPrimary : t.textMuted)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(sel ? t.chipBgStrong : Color.clear)
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 8)

            Rectangle().fill(t.borderSubtle).frame(height: 1)

            // Tab Content
            Group {
                switch vm.selectedTab {
                case 0: masterPromptTab
                case 1: providersTab
                case 2: savingsTab
                case 3: skillsTab
                default: masterPromptTab
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .background(LiquidGlassBackdrop(cornerRadius: 15, isDark: isDark))
        .preferredColorScheme(vm.appearanceMode.swiftUIScheme)
    }

    // MARK: Tab 0 — Master Prompt (Avant/Après % + Context Engineering Playbook)

    private var masterPromptTab: some View {
        let res = vm.analysis
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Master Prompt (0 coût IA · remplace prompt-master)")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(t.textSecondary)
                Spacer()
                // 3-mode toggle: Compact | Structuré | Caveman
                HStack(spacing: 2) {
                    ForEach(MasterPromptMode.allCases, id: \.self) { m in
                        Button(action: { vm.mpMode = m }) {
                            Text(m.label)
                                .font(.system(size: 10.5, weight: vm.mpMode == m ? .semibold : .medium))
                                .padding(.horizontal, 6.5)
                                .padding(.vertical, 2.5)
                                .background(vm.mpMode == m ? (m == .caveman ? t.emerald.opacity(0.20) : t.chipBgStrong) : Color.clear)
                                .foregroundColor(vm.mpMode == m ? (m == .caveman ? t.emerald : t.textPrimary) : t.textMuted)
                                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .background(t.chipBg)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }

            // Persistent Hard Rules Chips (saved across sessions)
            HStack(spacing: 5) {
                ruleChip("OF", isOn: $vm.mpOptimumFrontier)
                ruleChip("Karpathy", isOn: $vm.mpKarpathy)
                ruleChip("Pocock", isOn: $vm.mpPocock)
                ruleChip("Ponytail", isOn: $vm.mpPonytail)
                ruleChip("Kowalski", isOn: $vm.mpKowalski)
                Spacer()
            }

            // Single Input Box
            ZStack(alignment: .topLeading) {
                if vm.draftPrompt.isEmpty {
                    Text("Ex. Bonjour, tu es un expert mondial, s’il te plaît pense étape par étape et corrige le bug sur...")
                        .font(.system(size: 12))
                        .foregroundColor(t.textMuted)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .allowsHitTesting(false)
                }
                TextEditor(text: $vm.draftPrompt)
                    .font(.system(size: 12.5))
                    .foregroundColor(t.textPrimary)
                    .scrollContentBackground(.hidden)
                    .padding(6)
            }
            .frame(height: 92)
            .background(t.inputBg)
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(t.border, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            // Avant -> Après Token Savings Bar
            HStack(spacing: 8) {
                if res.tokensBefore > 0 {
                    Text("Brut \(res.tokensBefore) tok → Optimisé \(res.tokensAfter) tok")
                        .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                        .foregroundColor(t.textPrimary)

                    let pctVal = Int(round(res.savedPct))
                    let compactPctVal = Int(round(res.compactSavedPct))
                    let badgeText: String = {
                        if pctVal > 0 { return "-\(pctVal) % économisés" }
                        if compactPctVal > 0 { return "Bruit -\(compactPctVal) % · +règles" }
                        if pctVal == 0 { return "0 % (déjà net)" }
                        return "+\(abs(pctVal)) % struct."
                    }()
                    let isPositive = pctVal > 0 || compactPctVal > 0
                    Text(badgeText)
                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(isPositive ? t.emerald.opacity(0.16) : t.chipBg)
                        .foregroundColor(isPositive ? t.emerald : t.textSecondary)
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                } else {
                    Text("Analyse en temps réel dès la saisie")
                        .font(.system(size: 11.5))
                        .foregroundColor(t.textMuted)
                }
                Spacer()
                if res.tokensBefore > 0 {
                    Button(action: { showPreview.toggle() }) {
                        Text(showPreview ? "Masquer" : "Aperçu")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(t.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }

            // Applied Context Engineering Principles
            if !res.appliedRules.isEmpty {
                HStack(spacing: 6) {
                    Text(res.intent)
                        .font(.system(size: 10.5, weight: .semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(t.chipBgStrong)
                        .foregroundColor(t.textPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))

                    ForEach(res.appliedRules.prefix(3), id: \.self) { r in
                        Text(r)
                            .font(.system(size: 10.5))
                            .foregroundColor(t.textSecondary)
                    }
                }
            }

            // Preview of Rewritten Master Prompt
            if showPreview && !res.rewritten.isEmpty {
                ScrollView {
                    Text(res.rewritten)
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundColor(t.textPrimary.opacity(0.92))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                        .padding(9)
                }
                .frame(maxHeight: 110)
                .background(t.card)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(t.borderSubtle, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }

            Spacer(minLength: 2)

            if !vm.promptFeedback.isEmpty {
                Text(vm.promptFeedback)
                    .font(.system(size: 11))
                    .foregroundColor(t.emerald)
            }

            // Action Bar
            HStack(spacing: 8) {
                Button(action: {
                    let out = vm.analysis
                    guard !out.rewritten.isEmpty else { return }
                    vm.onSendToTargetApp?(out.rewritten, true)
                }) {
                    HStack(spacing: 5) {
                        Text("Optimiser & Envoyer")
                            .font(.system(size: 12, weight: .semibold))
                        Text("⌘↩")
                            .font(.system(size: 10.5, design: .monospaced))
                            .opacity(0.70)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(t.primaryActionBg)
                    .foregroundColor(t.primaryActionFg)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(vm.isBusy || vm.draftPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Button(action: {
                    let c = MasterPromptEngine.compactSessionText(vm.draftPrompt)
                    guard !c.text.isEmpty else { return }
                    vm.onRecordPromptStat?(c.before, c.after, "Compact")
                    vm.draftPrompt = c.text
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(c.text, forType: .string)
                    vm.promptFeedback = "Compacté : \(c.before)→\(c.after) tok (-\(Int(round(c.savedPct))) %) copié."
                }) {
                    Text("Compacter")
                        .font(.system(size: 11.5, weight: .medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(t.neutralButton)
                        .foregroundColor(t.textPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)

                Button(action: {
                    let out = vm.analysis
                    guard !out.rewritten.isEmpty else { return }
                    vm.onRecordPromptStat?(out.tokensBefore, out.tokensAfter, out.intent)
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(out.rewritten, forType: .string)
                    vm.promptFeedback = "Master Prompt copié (\(out.tokensBefore)→\(out.tokensAfter) tok)."
                }) {
                    Text("Copier")
                        .font(.system(size: 11.5, weight: .medium))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(t.chipBg)
                        .foregroundColor(t.textSecondary)
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)

                Spacer()

                if !vm.hasAccessibility {
                    Button(action: { vm.onRequestAccessibility?() }) {
                        Text("Envoi auto…")
                            .font(.system(size: 11))
                            .foregroundColor(t.amber)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func ruleChip(_ label: String, isOn: Binding<Bool>) -> some View {
        Button(action: { isOn.wrappedValue.toggle() }) {
            Text(label)
                .font(.system(size: 10, weight: isOn.wrappedValue ? .semibold : .medium))
                .padding(.horizontal, 6.5)
                .padding(.vertical, 2.5)
                .background(isOn.wrappedValue ? t.chipBgStrong : t.chipBg.opacity(0.6))
                .foregroundColor(isOn.wrappedValue ? t.textPrimary : t.textMuted)
                .overlay(
                    RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                        .stroke(isOn.wrappedValue ? t.border : Color.clear, lineWidth: 0.75)
                )
                .clipShape(RoundedRectangle(cornerRadius: 4.5, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: Tab 1 — Fournisseurs (Active Selection + Clear Remaining Quotas)

    private var providersTab: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                let detectedCount = vm.snapshot?.providers?.count ?? 0
                let modeLabel = vm.snapshot?.active_provider_mode == "manual"
                    ? "Fournisseur épinglé · \(detectedCount) détectés"
                    : "Détection auto · \(detectedCount) abonnements / outils"
                Text(modeLabel)
                    .font(.system(size: 11.5))
                    .foregroundColor(t.textSecondary)
                Spacer()
                if vm.snapshot?.active_provider_mode == "manual" {
                    Button(action: { vm.onSelectProvider?("auto") }) {
                        Text("Revenir en Auto")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(t.textPrimary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(t.neutralButton)
                            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }

            if !vm.hasAccessibility {
                HStack(spacing: 8) {
                    Image(systemName: "rectangle.and.text.magnifyingglass")
                        .font(.system(size: 12))
                        .foregroundColor(t.amber)
                    Text("Autorise Accessibilité pour greffer la barre pile au-dessus de la zone de texte.")
                        .font(.system(size: 11))
                        .foregroundColor(t.textSecondary)
                        .lineLimit(2)
                    Spacer()
                    Button(action: { vm.onRequestAccessibility?() }) {
                        Text("Activer")
                            .font(.system(size: 11, weight: .semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(t.amber.opacity(0.18))
                            .foregroundColor(t.amber)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(t.chipBg)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(t.amber.opacity(0.35), lineWidth: 0.8))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }

            // Live System strip: GPU & Token Throughput (real measurements, honest N/D)
            let gpu = vm.snapshot?.gpu
            let sp = vm.snapshot?.speed
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(gpu?.available == true ? (gpu?.name ?? "GPU local") : "GPU local")
                        .font(.system(size: 10.5))
                        .foregroundColor(t.textMuted)
                        .lineLimit(1)
                    if gpu?.available == true, let util = gpu?.utilization_pct {
                        HStack(spacing: 6) {
                            Text("\(Int(round(util))) %")
                                .font(.system(size: 13, weight: .bold).monospacedDigit())
                                .foregroundColor(util >= 85 ? t.amber : t.textPrimary)
                            if let used = gpu?.vram_used_mb, let tot = gpu?.vram_total_mb, tot > 0 {
                                Text("\(used)/\(tot) Mo")
                                    .font(.system(size: 10.5).monospacedDigit())
                                    .foregroundColor(t.textSecondary)
                            }
                        }
                    } else {
                        Text("N/D")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(t.textMuted)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(t.card)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(t.borderSubtle, lineWidth: 0.8))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text("Vitesse tokens")
                        .font(.system(size: 10.5))
                        .foregroundColor(t.textMuted)
                    if let tps = sp?.tok_per_sec ?? vm.activeProvider?.tok_per_sec {
                        HStack(spacing: 5) {
                            Text(String(format: "%.1f tok/s", tps))
                                .font(.system(size: 13, weight: .bold).monospacedDigit())
                                .foregroundColor(t.emerald)
                            if let avg = sp?.avg_tok_per_sec ?? vm.activeProvider?.avg_tok_per_sec {
                                Text(String(format: "moy %.0f", avg))
                                    .font(.system(size: 10.5).monospacedDigit())
                                    .foregroundColor(t.textSecondary)
                            }
                        }
                    } else {
                        Text("N/D (session)")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(t.textMuted)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(t.card)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(t.borderSubtle, lineWidth: 0.8))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }

            ScrollView {
                VStack(spacing: 8) {
                    ForEach(vm.snapshot?.providers ?? []) { p in
                        providerCard(p)
                    }
                }
            }
        }
    }

    private func providerCard(_ p: SnapshotV4.ProviderInfo) -> some View {
        let isActive = p.is_active == true
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                ProviderLogoView(providerId: p.id, isDark: isDark, size: 22)
                VStack(alignment: .leading, spacing: 1) {
                    Text(p.name.replacingOccurrences(of: "Google · ", with: "").replacingOccurrences(of: "Anthropic · ", with: ""))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(t.textPrimary)
                    if let model = p.model, !model.isEmpty {
                        Text(model)
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(t.textMuted)
                            .lineLimit(1)
                    }
                }
                Spacer()
                if isActive {
                    Text("ACTIF")
                        .font(.system(size: 9.5, weight: .bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(t.emerald.opacity(0.16))
                        .foregroundColor(t.emerald)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                } else {
                    Button(action: { vm.onSelectProvider?(p.id) }) {
                        Text("Utiliser")
                            .font(.system(size: 10.5, weight: .medium))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(t.chipBg)
                            .foregroundColor(t.textSecondary)
                            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }

            // Quota windows (Hero remaining % + crisp progress bar)
            let wins = p.windows ?? []
            if !wins.isEmpty {
                HStack(spacing: 8) {
                    ForEach(wins) { w in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(w.label)
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundColor(t.textSecondary)
                                Spacer()
                                if w.is_quota == true, let rem = w.remaining_pct {
                                    Text("\(Int(round(rem))) % rest.")
                                        .font(.system(size: 13, weight: .bold).monospacedDigit())
                                        .foregroundColor(rem <= 10 ? t.crimson : (rem <= 25 ? t.amber : t.emerald))
                                } else if let sess = w.sessions {
                                    Text("\(sess) sess.")
                                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                                        .foregroundColor(t.textPrimary)
                                } else if let detail = w.detail {
                                    Text(detail)
                                        .font(.system(size: 10.5))
                                        .foregroundColor(t.textMuted)
                                        .lineLimit(1)
                                }
                            }
                            if w.is_quota == true, let rem = w.remaining_pct {
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        RoundedRectangle(cornerRadius: 2.5)
                                            .fill(t.trackBg)
                                        RoundedRectangle(cornerRadius: 2.5)
                                            .fill(rem <= 10 ? t.crimson : (rem <= 25 ? t.amber : t.emerald))
                                            .frame(width: max(3, geo.size.width * CGFloat(rem / 100.0)))
                                    }
                                }
                                .frame(height: 5)
                                if let reset = w.reset_in {
                                    Text(reset)
                                        .font(.system(size: 10))
                                        .foregroundColor(t.textMuted)
                                }
                            } else if let cost = w.cost_usd, cost > 0 {
                                Text("$\(String(format: "%.2f", cost)) · \(vm.formatK(w.tokens ?? 0)) tok")
                                    .font(.system(size: 10).monospacedDigit())
                                    .foregroundColor(t.textMuted)
                            }
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(t.inputBg)
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(t.borderSubtle, lineWidth: 0.8))
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                }
            }

            // Footer: Context % + honest source + Handoff if low
            HStack {
                Text(p.quota_source ?? "")
                    .font(.system(size: 10.5))
                    .foregroundColor(t.textMuted)
                Spacer()
                if let tps = p.tok_per_sec {
                    Text(String(format: "%.1f tok/s", tps))
                        .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                        .foregroundColor(t.emerald)
                }
                if let ctx = p.context_pct {
                    Text("Contexte : \(Int(round(ctx))) %")
                        .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                        .foregroundColor(ctx >= 75 ? t.amber : t.textSecondary)
                }
                if p.low_remaining_alert == true {
                    Button(action: {
                        let hp = MasterPromptEngine.handoffPrompt(
                            provider: p.name,
                            window: p.windows?.first?.label ?? "5h",
                            remainingPct: p.min_remaining_pct ?? 0
                        )
                        vm.onSendToTargetApp?(hp, false)
                        vm.promptFeedback = "Prompt Handoff prêt."
                    }) {
                        Text("Préparer Handoff")
                            .font(.system(size: 10.5, weight: .semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(t.crimson)
                            .foregroundColor(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(11)
        .background(isActive ? t.cardActive : t.card)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(isActive ? t.textPrimary.opacity(0.24) : t.borderSubtle, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    // MARK: Tab 2 — Économies (Real Measured Savings + Optional Accelerators)

    private var savingsTab: some View {
        let s = vm.snapshot?.savings
        let mp = s?.master_prompt
        let st = vm.snapshot?.storage
        return VStack(alignment: .leading, spacing: 12) {
            // 3 Crisp KPI Cards (100% real measured numbers, zero hardcoded fake %)
            HStack(spacing: 8) {
                kpiBox(
                    title: "Tokens économisés",
                    value: vm.formatK(s?.total_saved_tokens ?? 0),
                    sub: String(format: "-%.1f %% mesuré", s?.total_saved_pct ?? 0)
                )
                kpiBox(
                    title: "Aujourd’hui",
                    value: vm.formatK(s?.today_saved_tokens ?? 0),
                    sub: String(format: "-%.1f %% aujourd’hui", s?.today_saved_pct ?? 0)
                )
                kpiBox(
                    title: "Master Prompt",
                    value: "\(mp?.count ?? 0) prompts",
                    sub: (mp?.count ?? 0) > 0
                        ? String(format: "%@ tok (-%.0f %%)", vm.formatK(mp?.saved_tokens ?? 0), mp?.saved_pct ?? 0)
                        : "En attente du 1er prompt"
                )
            }

            Text("Accélérateurs optionnels (détectés automatiquement)")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(t.textSecondary)

            ScrollView {
                VStack(spacing: 6) {
                    ForEach(vm.snapshot?.accelerators ?? []) { acc in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(acc.name)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(t.textPrimary)
                                    Text(acc.status)
                                        .font(.system(size: 9.5, weight: .semibold))
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 1.5)
                                        .background(acc.installed ? t.emerald.opacity(0.16) : t.chipBg)
                                        .foregroundColor(acc.installed ? t.emerald : t.textMuted)
                                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                                }
                                Text(acc.installed ? acc.measured : acc.benefit)
                                    .font(.system(size: 11))
                                    .foregroundColor(t.textSecondary)
                                    .lineLimit(2)
                            }
                            Spacer()
                            if !acc.installed {
                                Button(action: {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(acc.install_cmd, forType: .string)
                                    copiedInstallId = acc.id
                                }) {
                                    Text(copiedInstallId == acc.id ? "Copié ✓" : "Installer")
                                        .font(.system(size: 10.5, weight: .medium))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(t.neutralButton)
                                        .foregroundColor(t.textPrimary)
                                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 9)
                        .background(t.card)
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(t.borderSubtle, lineWidth: 1))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    if let clients = vm.snapshot?.clients, !clients.isEmpty {
                        Text("Vérification par client (Codex · T3/OpenCode · Claude · OpenBot)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(t.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 4)
                        ForEach(clients) { c in
                            HStack(spacing: 8) {
                                Text(c.name)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(t.textPrimary)
                                    .frame(width: 112, alignment: .leading)
                                toolPill("RTK", ok: c.rtk)
                                toolPill("CM", ok: c.code_mode)
                                toolPill("Gr", ok: c.graphify)
                                toolPill("Rx", ok: c.repomix)
                                Spacer()
                                Text(c.status)
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundColor(c.score == 4 ? t.emerald : t.amber)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(t.card)
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(t.borderSubtle, lineWidth: 0.7))
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                            .help(c.note)
                        }
                    }
                }
            }

            // Honest local persistence footer
            HStack {
                Image(systemName: "internaldrive")
                    .font(.system(size: 10.5))
                    .foregroundColor(t.textMuted)
                Text("Enregistré en local : \(st?.snapshots_count ?? 0) relevés · \(st?.prompts_count ?? 0) stats prompt (0 texte sauvegardé)")
                    .font(.system(size: 10.5))
                    .foregroundColor(t.textMuted)
                Spacer()
            }
        }
    }

    private func kpiBox(title: String, value: String, sub: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 10.5))
                .foregroundColor(t.textMuted)
            Text(value)
                .font(.system(size: 16, weight: .bold).monospacedDigit())
                .foregroundColor(t.textPrimary)
                .lineLimit(1)
            Text(sub)
                .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                .foregroundColor(t.emerald)
                .lineLimit(1)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(t.card)
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(t.borderSubtle, lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
    }

    private func toolPill(_ label: String, ok: Bool) -> some View {
        Text(label)
            .font(.system(size: 9.5, weight: .semibold))
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(ok ? t.emerald.opacity(0.16) : t.crimson.opacity(0.14))
            .foregroundColor(ok ? t.emerald : t.crimson)
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
    }

    // MARK: Tab 3 — Skills (Portable built-in skills + detected local skills)

    private var skillsTab: some View {
        let allSkills = vm.snapshot?.skills ?? []
        let filtered = allSkills.filter {
            vm.skillSearch.isEmpty
                || $0.name.lowercased().contains(vm.skillSearch.lowercased())
                || ($0.description ?? "").lowercased().contains(vm.skillSearch.lowercased())
        }
        let builtins = filtered.filter { $0.builtin == true }
        let locals = filtered.filter { $0.builtin != true }
        let activeCount = allSkills.filter { $0.enabled }.count
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                        .foregroundColor(t.textMuted)
                    TextField("Rechercher un skill…", text: $vm.skillSearch)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .foregroundColor(t.textPrimary)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(t.inputBg)
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(t.borderSubtle, lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))

                Text("\(activeCount)/\(allSkills.count) actifs")
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundColor(t.textSecondary)
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    if !builtins.isEmpty {
                        Text("Intégrés (portables — fonctionnent partout sans installation)")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(t.textMuted)
                        ForEach(builtins) { sk in
                            HStack(spacing: 8) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(sk.name)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(t.textPrimary)
                                    if let desc = sk.description, !desc.isEmpty {
                                        Text(desc)
                                            .font(.system(size: 10.5))
                                            .foregroundColor(t.textSecondary)
                                            .lineLimit(2)
                                    }
                                }
                                Spacer()
                                Button(action: {
                                    if let body = sk.body {
                                        vm.draftPrompt = body
                                        vm.selectedTab = 0
                                        vm.promptFeedback = "Skill \(sk.name) inséré."
                                    }
                                }) {
                                    Text("Insérer")
                                        .font(.system(size: 10.5, weight: .medium))
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3.5)
                                        .background(t.neutralButton)
                                        .foregroundColor(t.textPrimary)
                                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                Button(action: {
                                    if let body = sk.body {
                                        NSPasteboard.general.clearContents()
                                        NSPasteboard.general.setString(body, forType: .string)
                                        vm.promptFeedback = "Skill \(sk.name) copié."
                                    }
                                }) {
                                    Text("Copier")
                                        .font(.system(size: 10.5))
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3.5)
                                        .background(t.chipBg)
                                        .foregroundColor(t.textSecondary)
                                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(t.card)
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(t.borderSubtle, lineWidth: 0.8))
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }

                    if !locals.isEmpty {
                        Text("Locaux détectés (\(locals.count))")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(t.textMuted)
                            .padding(.top, builtins.isEmpty ? 0 : 4)
                        ForEach(locals) { sk in
                            HStack(spacing: 8) {
                                VStack(alignment: .leading, spacing: 1) {
                                    HStack(spacing: 5) {
                                        Text(sk.name)
                                            .font(.system(size: 11.5, weight: .medium))
                                            .foregroundColor(sk.enabled ? t.textPrimary : t.textMuted)
                                        if let src = sk.source {
                                            Text(src)
                                                .font(.system(size: 9))
                                                .padding(.horizontal, 4)
                                                .padding(.vertical, 1)
                                                .background(t.chipBg)
                                                .foregroundColor(t.textMuted)
                                                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                                        }
                                    }
                                    if let desc = sk.description, !desc.isEmpty {
                                        Text(desc)
                                            .font(.system(size: 10))
                                            .foregroundColor(t.textSecondary)
                                            .lineLimit(1)
                                    }
                                }
                                Spacer()
                                Toggle("", isOn: Binding(
                                    get: { sk.enabled },
                                    set: { _ in vm.onToggleSkill?(sk.name) }
                                ))
                                .toggleStyle(.switch)
                                .controlSize(.mini)
                                .labelsHidden()
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(t.card)
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(t.borderSubtle, lineWidth: 0.7))
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Panels

final class NonActivatingPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

final class KeyableFloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

// MARK: - AppDelegate (Self-Contained Bundle, Zero Hardcoded Personal Paths)

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let vm = UsageControlVM()
    private var statusItem: NSStatusItem!
    private var bubblePanel: NonActivatingPanel!
    private var drawerPanel: KeyableFloatingPanel!

    private let defaults = UserDefaults.standard
    private let kTargetApp = "uc_target_app"
    private let kPinnedEverywhere = "uc_pinned_everywhere"
    private let kAppearanceMode = "uc_appearance_mode"
    private let kOffsetXPrefix = "uc_offset_x_"
    private let kOffsetYPrefix = "uc_offset_y_"

    private var effectiveTargetKey: String {
        (vm.targetAppName == "Auto (IA)" || vm.targetAppName == "App active") ? vm.activeHostAppName : vm.targetAppName
    }

    private var isHiddenByUser = false
    private let autoAIApps = ["OpenBot", "Codex", "T3 Code", "T3", "Claude", "Cursor", "Antigravity", "Windsurf", "Terminal", "Warp", "Ghostty"]
    private var notifiedLowKeys = Set<String>()
    private var lastInputRelativeAnchor: [String: (dxCenter: CGFloat, topFromWinBottom: CGFloat)] = [:]
    private var lastScan = Date.distantPast
    private var lastAnchorPID: pid_t?
    private var lastComposer: AXUIElement?
    private var positionTimer: Timer?
    private var metricsTimer: Timer?

    private let bubbleWidth: CGFloat = 580
    private let bubbleHeight: CGFloat = 40
    private let drawerWidth: CGFloat = 580
    private let drawerHeight: CGFloat = 476
    private let launchAgentLabel = "dev.sheikhtechnologies.usage-control"
    private var launchAgentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(launchAgentLabel).plist")
    }
    private var isAutostartEnabled: Bool {
        FileManager.default.fileExists(atPath: launchAgentURL.path)
    }

    /// Self-contained resolution: Bundle Contents/Resources/usage_control.py first, then sibling dev fallback.
    private var resolvedScriptPath: String {
        if let res = Bundle.main.resourceURL?.appendingPathComponent("usage_control.py"),
           FileManager.default.fileExists(atPath: res.path) {
            return res.path
        }
        let appDir = Bundle.main.bundleURL.deletingLastPathComponent()
        let parentScript = appDir.deletingLastPathComponent().appendingPathComponent("usage_control.py")
        if FileManager.default.fileExists(atPath: parentScript.path) {
            return parentScript.path
        }
        return appDir.appendingPathComponent("usage_control.py").path
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        wireViewModel()
        setupMenuBar()
        setupPanels()
        refreshMetrics()
        updatePosition()

        positionTimer = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: true) { [weak self] _ in
            self?.updatePosition()
        }
        metricsTimer = Timer.scheduledTimer(withTimeInterval: 15.0, repeats: true) { [weak self] _ in
            self?.refreshMetrics()
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(activeAppChanged),
            name: NSWorkspace.didActivateApplicationNotification, object: nil
        )
    }

    private func wireViewModel() {
        vm.onToggleDrawer = { [weak self] in self?.toggleDrawer() }
        vm.onSelectTargetApp = { [weak self] name in self?.setTargetApp(name) }
        vm.onSelectProvider = { [weak self] pid in self?.setActiveProvider(pid) }
        vm.onTogglePin = { [weak self] in self?.togglePin() }
        vm.onSetAppearance = { [weak self] mode in self?.setAppearance(mode) }
        vm.onNudge = { [weak self] dy in self?.nudgeY(dy) }
        vm.onResetPosition = { [weak self] in self?.resetOffset() }
        vm.onRefresh = { [weak self] in self?.refreshMetrics() }
        vm.onToggleSkill = { [weak self] name in self?.toggleSkill(name) }
        vm.onSendToTargetApp = { [weak self] text, autoEnter in self?.sendToTargetApp(text: text, autoEnter: autoEnter) }
        vm.onRecordPromptStat = { [weak self] b, a, intent in self?.recordPromptStat(before: b, after: a, intent: intent) }
        vm.onRequestAccessibility = { [weak self] in self?.requestAccessibility() }
    }

    @objc private func activeAppChanged() { updatePosition() }

    private func setupPanels() {
        bubblePanel = NonActivatingPanel(
            contentRect: NSRect(x: 300, y: 180, width: bubbleWidth, height: bubbleHeight),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false
        )
        bubblePanel.level = .floating
        bubblePanel.isOpaque = false
        bubblePanel.backgroundColor = .clear
        bubblePanel.hasShadow = true
        bubblePanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        bubblePanel.hidesOnDeactivate = false

        let pillView = CompactBarView(
            vm: vm,
            onDragDelta: { [weak self] dx, dy in
                guard let self = self else { return }
                let kx = self.kOffsetXPrefix + self.effectiveTargetKey
                let ky = self.kOffsetYPrefix + self.effectiveTargetKey
                self.defaults.set(self.defaults.double(forKey: kx) + Double(dx), forKey: kx)
                self.defaults.set(self.defaults.double(forKey: ky) + Double(dy), forKey: ky)
                self.updatePosition()
            },
            onShowAnchorMenu: { [weak self] in self?.showAnchorMenu() },
            onShowProviderMenu: { [weak self] in self?.showProviderMenu() }
        )
        let pillHost = NSHostingView(rootView: pillView)
        pillHost.frame = NSRect(x: 0, y: 0, width: bubbleWidth, height: bubbleHeight)
        bubblePanel.contentView = pillHost

        drawerPanel = KeyableFloatingPanel(
            contentRect: NSRect(x: 300, y: 228, width: drawerWidth, height: drawerHeight),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false
        )
        drawerPanel.level = .floating
        drawerPanel.isOpaque = false
        drawerPanel.backgroundColor = .clear
        drawerPanel.hasShadow = true
        drawerPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let drawerHost = NSHostingView(rootView: CockpitDrawerView(vm: vm))
        drawerHost.frame = NSRect(x: 0, y: 0, width: drawerWidth, height: drawerHeight)
        drawerPanel.contentView = drawerHost

        applyAppearanceToPanels()
    }

    private func setAppearance(_ mode: AppearanceMode) {
        vm.appearanceMode = mode
        defaults.set(mode.rawValue, forKey: kAppearanceMode)
        applyAppearanceToPanels()
        rebuildStatusMenu()
    }

    private func applyAppearanceToPanels() {
        let app = vm.appearanceMode.nsAppearance
        bubblePanel?.appearance = app
        drawerPanel?.appearance = app
    }

    @objc private func pickAppearance(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let mode = AppearanceMode(rawValue: raw) {
            setAppearance(mode)
        }
    }

    private func loadMenuBarIcon() -> NSImage? {
        if let url = Bundle.main.resourceURL?.appendingPathComponent("MenuBarIcon@2x.png"),
           let img = NSImage(contentsOf: url) {
            img.isTemplate = true
            img.size = NSSize(width: 18, height: 18)
            return img
        }
        guard let url = Bundle.main.resourceURL?.appendingPathComponent("AppIcon.icns"),
              let img = NSImage(contentsOf: url) else { return nil }
        img.size = NSSize(width: 18, height: 18)
        return img
    }

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let btn = statusItem.button {
            if let icon = loadMenuBarIcon() {
                btn.image = icon
                btn.imagePosition = .imageLeading
                btn.title = ""
            } else {
                btn.title = "UC"
            }
            btn.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .semibold)
            btn.toolTip = "Usage-control · Sheikh Technologies"
        }
        rebuildStatusMenu()
    }

    private func rebuildStatusMenu() {
        let menu = NSMenu()
        let hdr = NSMenuItem(title: "Usage-control · Local", action: nil, keyEquivalent: "")
        hdr.isEnabled = false
        menu.addItem(hdr)
        menu.addItem(.separator())

        let toggleItem = NSMenuItem(title: isHiddenByUser ? "Afficher la barre" : "Masquer la barre", action: #selector(toggleVisibility), keyEquivalent: "b")
        toggleItem.target = self
        menu.addItem(toggleItem)

        let openItem = NSMenuItem(title: vm.drawerOpen ? "Fermer le cockpit" : "Ouvrir le cockpit", action: #selector(menuToggleDrawer), keyEquivalent: "m")
        openItem.target = self
        menu.addItem(openItem)

        let pinItem = NSMenuItem(title: "Épingler sur toutes les apps", action: #selector(menuTogglePin), keyEquivalent: "p")
        pinItem.state = vm.pinnedEverywhere ? .on : .off
        pinItem.target = self
        menu.addItem(pinItem)

        let appMenu = NSMenu()
        for app in ["Auto (IA)", "OpenBot", "Codex", "T3 Code", "Claude", "Cursor", "Antigravity", "Terminal", "Warp", "Ghostty", "App active"] {
            let mi = NSMenuItem(title: app, action: #selector(pickTargetApp(_:)), keyEquivalent: "")
            mi.representedObject = app
            mi.state = (vm.targetAppName == app) ? .on : .off
            mi.target = self
            appMenu.addItem(mi)
        }
        let appSub = NSMenuItem(title: "App d’ancrage (\(vm.targetAppName))", action: nil, keyEquivalent: "")
        appSub.submenu = appMenu
        menu.addItem(appSub)

        let themeMenu = NSMenu()
        for mode in AppearanceMode.allCases {
            let mi = NSMenuItem(title: mode.label, action: #selector(pickAppearance(_:)), keyEquivalent: "")
            mi.representedObject = mode.rawValue
            mi.state = (vm.appearanceMode == mode) ? .on : .off
            mi.target = self
            themeMenu.addItem(mi)
        }
        let themeSub = NSMenuItem(title: "Apparence Liquid Glass (\(vm.appearanceMode.label))", action: nil, keyEquivalent: "")
        themeSub.submenu = themeMenu
        menu.addItem(themeSub)

        menu.addItem(.separator())
        let up = NSMenuItem(title: "Monter la barre (+12 px)", action: #selector(menuNudgeUp), keyEquivalent: "")
        up.target = self
        menu.addItem(up)
        let dn = NSMenuItem(title: "Descendre la barre (-12 px)", action: #selector(menuNudgeDown), keyEquivalent: "")
        dn.target = self
        menu.addItem(dn)
        let rst = NSMenuItem(title: "Regreffer au-dessus du champ", action: #selector(menuResetOffset), keyEquivalent: "")
        rst.target = self
        menu.addItem(rst)

        menu.addItem(.separator())
        let autoStartItem = NSMenuItem(
            title: "Démarrer avec le Mac",
            action: #selector(menuToggleAutostart),
            keyEquivalent: ""
        )
        autoStartItem.state = isAutostartEnabled ? .on : .off
        autoStartItem.target = self
        menu.addItem(autoStartItem)

        let axItem = NSMenuItem(
            title: AXIsProcessTrusted() ? "Greffage auto & envoi direct : Actif ✓" : "Activer le greffage auto (Accessibilité)…",
            action: #selector(menuRequestAX), keyEquivalent: ""
        )
        axItem.target = self
        menu.addItem(axItem)

        let refItem = NSMenuItem(title: "Actualiser maintenant", action: #selector(menuRefresh), keyEquivalent: "r")
        refItem.target = self
        menu.addItem(refItem)

        menu.addItem(.separator())
        let quitItem = NSMenuItem(title: "Quitter Usage-control", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    private func showProviderMenu() {
        let menu = NSMenu()
        let autoItem = NSMenuItem(title: "Automatique (dernier actif)", action: #selector(pickProvider(_:)), keyEquivalent: "")
        autoItem.representedObject = "auto"
        autoItem.state = (vm.snapshot?.pinned_provider ?? "auto") == "auto" ? .on : .off
        autoItem.target = self
        menu.addItem(autoItem)
        menu.addItem(.separator())

        for p in vm.snapshot?.providers ?? [] {
            let mi = NSMenuItem(title: p.name, action: #selector(pickProvider(_:)), keyEquivalent: "")
            mi.representedObject = p.id
            mi.state = (vm.snapshot?.pinned_provider == p.id) ? .on : .off
            mi.target = self
            menu.addItem(mi)
        }
        menu.addItem(.separator())
        let openTab = NSMenuItem(title: "Voir tous les quotas…", action: #selector(openProvidersTab), keyEquivalent: "")
        openTab.target = self
        menu.addItem(openTab)

        let pt = NSPoint(x: 14, y: bubbleHeight + 4)
        menu.popUp(positioning: nil, at: pt, in: bubblePanel.contentView)
    }

    @objc private func pickProvider(_ sender: NSMenuItem) {
        if let pid = sender.representedObject as? String { setActiveProvider(pid) }
    }

    @objc private func openProvidersTab() {
        vm.selectedTab = 1
        if !vm.drawerOpen { toggleDrawer() }
    }

    private func showAnchorMenu() {
        let menu = NSMenu()
        let hdr = NSMenuItem(title: "App d’ancrage de la barre", action: nil, keyEquivalent: "")
        hdr.isEnabled = false
        menu.addItem(hdr)
        menu.addItem(.separator())

        let presets = ["Auto (IA)", "OpenBot", "Codex", "T3 Code", "Claude", "Cursor", "Antigravity", "Terminal", "Warp", "Ghostty", "App active"]
        for name in presets {
            let mi = NSMenuItem(title: name, action: #selector(pickTargetApp(_:)), keyEquivalent: "")
            mi.representedObject = name
            mi.state = (vm.targetAppName == name) ? .on : .off
            mi.target = self
            menu.addItem(mi)
        }
        menu.addItem(.separator())
        let pin = NSMenuItem(title: "Épingler partout", action: #selector(menuTogglePin), keyEquivalent: "")
        pin.state = vm.pinnedEverywhere ? .on : .off
        pin.target = self
        menu.addItem(pin)
        let rst = NSMenuItem(title: "Recentrer", action: #selector(menuResetOffset), keyEquivalent: "")
        rst.target = self
        menu.addItem(rst)

        let pt = NSPoint(x: bubbleWidth - 140, y: bubbleHeight + 4)
        menu.popUp(positioning: nil, at: pt, in: bubblePanel.contentView)
    }

    @objc private func pickTargetApp(_ sender: NSMenuItem) {
        if let name = sender.representedObject as? String { setTargetApp(name) }
    }

    private func setTargetApp(_ name: String) {
        vm.targetAppName = name
        defaults.set(name, forKey: kTargetApp)
        rebuildStatusMenu()
        updatePosition()
    }

    private func setActiveProvider(_ pid: String) {
        let script = resolvedScriptPath
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
            proc.arguments = [script, "--set-provider", pid]
            try? proc.run()
            proc.waitUntilExit()
            DispatchQueue.main.async { self?.refreshMetrics() }
        }
    }

    private func recordPromptStat(before: Int, after: Int, intent: String) {
        let script = resolvedScriptPath
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
            proc.arguments = [script, "--record-prompt", "\(before)", "\(after)", intent]
            try? proc.run()
            proc.waitUntilExit()
            DispatchQueue.main.async { self?.refreshMetrics() }
        }
    }

    @objc private func toggleVisibility() {
        isHiddenByUser.toggle()
        if isHiddenByUser {
            bubblePanel.orderOut(nil)
            drawerPanel.orderOut(nil)
            vm.drawerOpen = false
        } else {
            updatePosition()
        }
        rebuildStatusMenu()
    }

    @objc private func menuToggleDrawer() { toggleDrawer() }
    @objc private func menuTogglePin() { togglePin() }
    @objc private func menuNudgeUp() { nudgeY(12) }
    @objc private func menuNudgeDown() { nudgeY(-12) }
    @objc private func menuResetOffset() { resetOffset() }
    @objc private func menuRequestAX() { requestAccessibility() }
    @objc private func menuRefresh() { refreshMetrics() }
    @objc private func quitApp() { NSApp.terminate(nil) }

    private func togglePin() {
        vm.pinnedEverywhere.toggle()
        defaults.set(vm.pinnedEverywhere, forKey: kPinnedEverywhere)
        rebuildStatusMenu()
        updatePosition()
    }

    private func nudgeY(_ dy: CGFloat) {
        let ky = kOffsetYPrefix + effectiveTargetKey
        defaults.set(defaults.double(forKey: ky) + Double(dy), forKey: ky)
        updatePosition()
    }

    private func resetOffset() {
        defaults.set(0.0, forKey: kOffsetXPrefix + effectiveTargetKey)
        defaults.set(0.0, forKey: kOffsetYPrefix + effectiveTargetKey)
        updatePosition()
    }

    private func toggleDrawer() {
        vm.drawerOpen.toggle()
        if vm.drawerOpen {
            positionDrawerAboveBubble()
            drawerPanel.orderFrontRegardless()
            NSApp.activate(ignoringOtherApps: true)
            drawerPanel.makeKey()
        } else {
            drawerPanel.orderOut(nil)
        }
        rebuildStatusMenu()
    }

    private func positionDrawerAboveBubble() {
        let bf = bubblePanel.frame
        let screen = NSScreen.screens.first(where: { $0.frame.intersects(bf) }) ?? NSScreen.main
        let sf = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        var x = bf.origin.x
        var y = bf.maxY + 8
        if y + drawerHeight > sf.maxY - 8 { y = max(sf.minY + 8, bf.minY - drawerHeight - 8) }
        x = max(sf.minX + 8, min(x, sf.maxX - drawerWidth - 8))
        drawerPanel.setFrame(NSRect(x: x, y: y, width: drawerWidth, height: drawerHeight), display: true)
    }

    private func requestAccessibility() {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            self?.vm.hasAccessibility = AXIsProcessTrusted()
            self?.rebuildStatusMenu()
        }
    }

    private func sendToTargetApp(text: String, autoEnter: Bool) {
        guard !vm.isBusy else { return }
        let target = effectiveTargetKey
        let isCompact = text == "/compact"
        let draft = vm.draftPrompt
        let result = vm.analysis
        let clipboard = NSPasteboard.general
        clipboard.clearContents()
        clipboard.setString(text, forType: .string)
        let revision = clipboard.changeCount
        let fallback = isCompact ? "/compact copié. Colle-le dans un champ vide." : "Copié. Colle le texte dans le champ de saisie."
        vm.promptFeedback = fallback
        guard AXIsProcessTrusted(), let app = NSWorkspace.shared.runningApplications.first(where: {
            hostName($0) == target
        }) else {
            if !vm.drawerOpen { vm.selectedTab = 0; toggleDrawer() }
            return
        }
        vm.isBusy = true
        if vm.drawerOpen { toggleDrawer() }
        let composer = lastAnchorPID == app.processIdentifier ? lastComposer : nil
        app.activate()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.20) { [weak self] in
            guard let self else { return }
            if let composer, NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier,
               self.focusedComposerValue(app) == nil {
                AXUIElementSetAttributeValue(composer, kAXFocusedAttribute as CFString, kCFBooleanTrue)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) { [weak self] in
            guard let self else { return }
            let val = self.focusedComposerValue(app)
            let isConfirmedEmpty = (val == "")
            let isUnreadableElectron = (val == nil && isCompact)
            guard clipboard.changeCount == revision, isConfirmedEmpty || isUnreadableElectron else {
                self.vm.isBusy = false
                if clipboard.changeCount != revision {
                    self.vm.promptFeedback = "Presse-papiers modifié. Brouillon conservé."
                } else if val != nil {
                    self.vm.promptFeedback = "Champ occupé. Brouillon conservé et texte copié."
                } else {
                    self.vm.promptFeedback = "Champ non confirmé. " + fallback
                }
                if !self.vm.drawerOpen { self.vm.selectedTab = 0; self.toggleDrawer() }
                return
            }
            self.key(9, flags: .maskCommand)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                self.vm.isBusy = false
                if isUnreadableElectron {
                    self.vm.promptFeedback = "/compact collé dans \(target) — vérifie puis appuie sur Entrée."
                    return
                }
                guard autoEnter else { return }
                if isCompact && target == "T3 Code" {
                    self.vm.promptFeedback = "/compact collé dans T3 Code — appuie sur Entrée pour valider."
                    return
                }
                guard self.focusedComposerValue(app) == text else {
                    self.vm.promptFeedback = "Vérifie le champ avant de valider. Brouillon conservé."
                    return
                }
                self.key(36)
                self.vm.promptFeedback = isCompact ? "Commande /compact transmise à " + target : "Texte transmis à " + target
                if !isCompact && self.vm.draftPrompt == draft {
                    self.vm.onRecordPromptStat?(result.tokensBefore, result.tokensAfter, result.intent)
                    self.vm.draftPrompt = ""
                }
            }
        }
    }

    private func key(_ code: CGKeyCode, flags: CGEventFlags = []) {
        for down in [true, false] {
            let event = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)
            event?.flags = flags
            event?.post(tap: .cghidEventTap)
        }
    }

    private func focusedComposerValue(_ app: NSRunningApplication) -> String? {
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier,
              let height = NSScreen.screens.first?.frame.height,
              let window = mainWindowRect(pid: app.processIdentifier, primaryHeight: height) else { return nil }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        var focused: AnyObject?
        guard AXUIElementCopyAttributeValue(element, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
              let focused, CFGetTypeID(focused) == AXUIElementGetTypeID() else { return nil }
        let field = focused as! AXUIElement
        guard axRectIfComposer(field, primaryHeight: height, winRect: window) != nil else { return nil }
        var value: AnyObject?
        guard AXUIElementCopyAttributeValue(field, kAXValueAttribute as CFString, &value) == .success else { return nil }
        return value as? String
    }

    private func hostName(_ app: NSRunningApplication) -> String {
        switch app.bundleIdentifier {
        case "com.openai.codex": return "Codex"
        case "com.t3tools.t3code": return "T3 Code"
        default: return app.localizedName ?? ""
        }
    }

    private func updatePosition() {
        guard !isHiddenByUser else { return }
        vm.hasAccessibility = AXIsProcessTrusted()
        guard let front = NSWorkspace.shared.frontmostApplication else { return }
        let frontName = hostName(front)
        let myPid = ProcessInfo.processInfo.processIdentifier

        let target = vm.targetAppName
        let matches: Bool
        if vm.pinnedEverywhere || target == "App active" {
            matches = true
        } else if front.processIdentifier == myPid {
            matches = true
        } else if target == "Auto (IA)" {
            matches = autoAIApps.contains(where: { frontName.localizedCaseInsensitiveContains($0) })
        } else {
            matches = frontName.localizedCaseInsensitiveContains(target)
        }

        guard matches else {
            if bubblePanel.isVisible { bubblePanel.orderOut(nil) }
            if drawerPanel.isVisible { drawerPanel.orderOut(nil); vm.drawerOpen = false }
            return
        }

        if front.processIdentifier != myPid && !frontName.isEmpty && vm.activeHostAppName != frontName {
            vm.activeHostAppName = frontName
        }
        let effectiveTarget = (target == "Auto (IA)" || target == "App active") ? vm.activeHostAppName : target

        let screen = NSScreen.main ?? NSScreen.screens.first!
        let primaryHeight = NSScreen.screens.first?.frame.height ?? screen.frame.height
        let ox = CGFloat(defaults.double(forKey: kOffsetXPrefix + effectiveTarget))
        let oy = CGFloat(defaults.double(forKey: kOffsetYPrefix + effectiveTarget))

        var bx: CGFloat = screen.visibleFrame.midX - bubbleWidth / 2.0 + ox
        var by: CGFloat = screen.visibleFrame.minY + 86 + oy

        let anchorPid: pid_t = (front.processIdentifier == myPid)
            ? (NSWorkspace.shared.runningApplications.first(where: { hostName($0).localizedCaseInsensitiveContains(effectiveTarget) })?.processIdentifier ?? front.processIdentifier)
            : front.processIdentifier

        let winRect = mainWindowRect(pid: anchorPid, primaryHeight: primaryHeight)

        let shouldScan = lastAnchorPID != anchorPid || Date().timeIntervalSince(lastScan) >= 2
        if lastAnchorPID != anchorPid { lastComposer = nil }
        if shouldScan {
            lastScan = Date()
            lastAnchorPID = anchorPid
        }
        if let axRect = findComposerRect(pid: anchorPid, primaryHeight: primaryHeight, winRect: winRect, allowScan: shouldScan) {
            bx = axRect.midX - bubbleWidth / 2.0 + ox
            by = axRect.maxY + 6 + oy
            if let wr = winRect {
                bx = max(wr.minX + 10, min(bx, wr.maxX - bubbleWidth - 10))
                lastInputRelativeAnchor[effectiveTarget] = (
                    dxCenter: axRect.midX - wr.midX,
                    topFromWinBottom: max(40, min(axRect.maxY - wr.minY, 240))
                )
            }
        } else if let wr = winRect {
            if let cached = lastInputRelativeAnchor[effectiveTarget] {
                bx = wr.midX + cached.dxCenter - bubbleWidth / 2.0 + ox
                by = wr.minY + cached.topFromWinBottom + 6 + oy
            } else {
                bx = wr.midX - bubbleWidth / 2.0 + ox
                by = wr.minY + 92 + oy
            }
            bx = max(wr.minX + 10, min(bx, wr.maxX - bubbleWidth - 10))
        }

        let sf = screen.visibleFrame
        bx = max(sf.minX + 8, min(bx, sf.maxX - bubbleWidth - 8))
        by = max(sf.minY + 8, min(by, sf.maxY - bubbleHeight - 8))

        let cur = bubblePanel.frame
        let movedEnough = abs(cur.origin.x - bx) >= 2.0 || abs(cur.origin.y - by) >= 2.0 || abs(cur.size.height - bubbleHeight) >= 1.0
        if movedEnough || !bubblePanel.isVisible {
            bubblePanel.setFrame(NSRect(x: bx, y: by, width: bubbleWidth, height: bubbleHeight), display: true)
        }
        if !bubblePanel.isVisible { bubblePanel.orderFrontRegardless() }
        if vm.drawerOpen { positionDrawerAboveBubble() }
    }

    @objc private func menuToggleAutostart() {
        let fm = FileManager.default
        let plistURL = launchAgentURL
        if isAutostartEnabled {
            let unload = Process()
            unload.executableURL = URL(fileURLWithPath: "/bin/launchctl")
            unload.arguments = ["unload", plistURL.path]
            try? unload.run()
            unload.waitUntilExit()
            try? fm.removeItem(at: plistURL)
        } else {
            let execPath = Bundle.main.executablePath ?? "/Applications/Usage-control.app/Contents/MacOS/UsageControlBubble"
            let dir = plistURL.deletingLastPathComponent()
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
            let plist = """
            <?xml version="1.0" encoding="UTF-8"?>
            <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
            <plist version="1.0">
            <dict>
              <key>Label</key>
              <string>\(launchAgentLabel)</string>
              <key>ProgramArguments</key>
              <array>
                <string>\(execPath)</string>
              </array>
              <key>RunAtLoad</key>
              <true/>
              <key>KeepAlive</key>
              <dict>
                <key>SuccessfulExit</key>
                <false/>
              </dict>
            </dict>
            </plist>
            """
            try? plist.write(to: plistURL, atomically: true, encoding: .utf8)
        }
        rebuildStatusMenu()
    }

    private func mainWindowRect(pid: pid_t, primaryHeight: CGFloat) -> NSRect? {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return nil
        }
        var best: NSRect?
        var bestArea: CGFloat = 0
        for w in list {
            guard (w[kCGWindowOwnerPID as String] as? pid_t) == pid,
                  (w[kCGWindowLayer as String] as? Int ?? 1) == 0,
                  let b = w[kCGWindowBounds as String] as? [String: CGFloat],
                  let x = b["X"], let y = b["Y"], let bw = b["Width"], let bh = b["Height"],
                  bw >= 240, bh >= 180 else { continue }
            let area = bw * bh
            if area > bestArea {
                bestArea = area
                best = NSRect(x: x, y: primaryHeight - y - bh, width: bw, height: bh)
            }
        }
        return best
    }

    private func axRectIfComposer(_ axEl: AXUIElement, primaryHeight: CGFloat, winRect: NSRect?) -> NSRect? {
        var roleObj: AnyObject?
        _ = AXUIElementCopyAttributeValue(axEl, kAXRoleAttribute as CFString, &roleObj)
        let role = (roleObj as? String) ?? ""
        var subroleObj: AnyObject?
        _ = AXUIElementCopyAttributeValue(axEl, kAXSubroleAttribute as CFString, &subroleObj)
        let subrole = (subroleObj as? String) ?? ""
        var editableObj: AnyObject?
        _ = AXUIElementCopyAttributeValue(axEl, "AXEditable" as CFString, &editableObj)
        let isEditable = (editableObj as? Bool) == true
        let isInput = role == "AXTextArea" || role == "AXTextField" || role == "AXComboBox"
            || subrole == "AXTextArea" || subrole == "AXContentEditable"
            || (isEditable && role != "AXWebArea")
        guard isInput else { return nil }

        var posVal: AnyObject?; var sizeVal: AnyObject?
        guard AXUIElementCopyAttributeValue(axEl, kAXPositionAttribute as CFString, &posVal) == .success,
              AXUIElementCopyAttributeValue(axEl, kAXSizeAttribute as CFString, &sizeVal) == .success,
              let pVal = posVal, let sVal = sizeVal else { return nil }
        var pt = CGPoint.zero; var sz = CGSize.zero
        AXValueGetValue(pVal as! AXValue, .cgPoint, &pt)
        AXValueGetValue(sVal as! AXValue, .cgSize, &sz)
        guard sz.width > 160, sz.height >= 18, sz.height < 420 else { return nil }
        let rect = NSRect(x: pt.x, y: primaryHeight - pt.y - sz.height, width: sz.width, height: sz.height)
        // Ignore search bars or fields in the upper half of the window so the bar never jumps up.
        if let wr = winRect, rect.midY > wr.minY + wr.height * 0.62 { return nil }
        return rect
    }

    private func findComposerRect(pid: pid_t, primaryHeight: CGFloat, winRect: NSRect?, allowScan: Bool) -> NSRect? {
        guard AXIsProcessTrusted() else { return nil }
        let appEl = AXUIElementCreateApplication(pid)
        // Enable Chromium/Electron accessibility tree exposure cleanly (standard macOS AX attribute)
        AXUIElementSetAttributeValue(appEl, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)

        var focused: AnyObject?
        if AXUIElementCopyAttributeValue(appEl, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
           let el = focused {
            let axEl = el as! AXUIElement
            if let rect = axRectIfComposer(axEl, primaryHeight: primaryHeight, winRect: winRect) {
                lastComposer = axEl
                return rect
            }
            // Electron/WebView often focuses a text child inside the editable composer container
            var parentObj: AnyObject?
            if AXUIElementCopyAttributeValue(axEl, kAXParentAttribute as CFString, &parentObj) == .success,
               let pEl = parentObj,
               let rect = axRectIfComposer(pEl as! AXUIElement, primaryHeight: primaryHeight, winRect: winRect) {
                lastComposer = pEl as! AXUIElement
                return rect
            }
        }
        guard allowScan else { return nil }

        // Reverse-order DFS on focused window: chat composers live at the bottom (last children) of Electron/Web DOMs
        var winObj: AnyObject?
        guard AXUIElementCopyAttributeValue(appEl, kAXFocusedWindowAttribute as CFString, &winObj) == .success,
              let winEl = winObj else { return nil }
        var stack: [AXUIElement] = [winEl as! AXUIElement]
        var visited = 0
        var best: NSRect?
        while !stack.isEmpty && visited < 120 {
            let cur = stack.removeLast()
            visited += 1
            if let r = axRectIfComposer(cur, primaryHeight: primaryHeight, winRect: winRect) {
                if best == nil || r.minY < best!.minY || (r.minY == best!.minY && r.width > best!.width) {
                    best = r
                    lastComposer = cur
                }
            }
            var kidsObj: AnyObject?
            if AXUIElementCopyAttributeValue(cur, kAXChildrenAttribute as CFString, &kidsObj) == .success,
               let kids = kidsObj as? [AXUIElement] {
                // Push last children last so LIFO stack explores the bottom of the DOM first
                for k in kids.suffix(20) {
                    stack.append(k)
                }
            }
        }
        return best
    }

    private func refreshMetrics() {
        let script = resolvedScriptPath
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
            proc.arguments = [script, "--json"]
            var env = ProcessInfo.processInfo.environment
            let home = FileManager.default.homeDirectoryForCurrentUser.path
            var pathParts = ["\(home)/.local/bin", "/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin"]
            let nvmDir = "\(home)/.nvm/versions/node"
            if let versions = try? FileManager.default.contentsOfDirectory(atPath: nvmDir) {
                for ver in versions.sorted(by: >) {
                    pathParts.append("\(nvmDir)/\(ver)/bin")
                }
            }
            env["PATH"] = pathParts.joined(separator: ":")
            proc.environment = env
            let pipe = Pipe()
            proc.standardOutput = pipe
            proc.standardError = Pipe()
            do {
                try proc.run()
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                proc.waitUntilExit()
                guard let snap = try? JSONDecoder().decode(SnapshotV4.self, from: data) else { return }
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    self.vm.snapshot = snap
                    if let activeAlert = snap.alerts?.first(where: { $0.is_active_provider == true }) {
                        let key = "\(activeAlert.provider_id ?? "")-\(activeAlert.window ?? "")"
                        if !self.notifiedLowKeys.contains(key) {
                            self.notifiedLowKeys.insert(key)
                            NSSound.beep()
                        }
                    }
                    if let btn = self.statusItem.button {
                        let isLow = snap.alerts?.contains(where: { $0.is_active_provider == true }) == true
                        if btn.image != nil {
                            btn.title = isLow ? " !" : ""
                        } else {
                            btn.title = isLow ? "UC !" : "UC"
                        }
                    }
                }
            } catch {
                // Silent retry next cycle
            }
        }
    }

    private func toggleSkill(_ name: String) {
        let script = resolvedScriptPath
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
            proc.arguments = [script, "--toggle-skill", name]
            try? proc.run()
            proc.waitUntilExit()
            DispatchQueue.main.async { self?.refreshMetrics() }
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
