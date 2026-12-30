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
        let net_saved_tokens: Int?
        let net_saved_pct: Double?
        let bloat_count: Int?
        let today_count: Int?
        let today_saved: Int?
        let today_pct: Double?
        let today_net_saved: Int?
        let today_net_pct: Double?
    }
    struct DailyRtkPoint: Decodable, Identifiable {
        var id: String { date }
        let date: String
        let commands: Int?
        let input_tokens: Int?
        let saved_tokens: Int?
        let saved_pct: Double?
    }
    struct DailyPromptPoint: Decodable, Identifiable {
        var id: String { date }
        let date: String
        let count: Int?
        let saved_tokens: Int?
    }
    struct MeasuredRtk: Decodable {
        let total_saved: Int?
        let filtered_input: Int?
        let filtered_pct: Double?
        let global_pct: Double?
        let bypass_proxy_pct: Double?
        let today_saved: Int?
        let today_input: Int?
        let today_pct: Double?
        let today_bypass_pct: Double?
        let bypass_alert: Bool?
        let week_commands: Int?
        let week_input: Int?
        let week_saved: Int?
        let week_pct: Double?
        let daily_7d: [DailyRtkPoint]?
        let source: String?
    }
    struct EstimatedLocal: Decodable {
        let prompt_count: Int?
        let prompt_saved: Int?
        let prompt_net_saved: Int?
        let prompt_pct: Double?
        let today_count: Int?
        let today_saved: Int?
        let today_pct: Double?
        let bloat_count: Int?
        let daily_7d: [DailyPromptPoint]?
        let source: String?
    }
    struct ConfigInfo: Decodable {
        let alert_threshold_pct: Double?
        let compact_threshold_pct: Double?
        let show_bar_speed: Bool?
        let show_bar_savings: Bool?
        let show_bar_host: Bool?
        let default_repo_path: String?
        let language: String?
    }
    struct GitContextInfo: Decodable {
        let repo: String?
        let path: String?
        let branch: String?
        let sha: String?
        let changed_files: [String]?
        let excluded_sensitive_count: Int?
    }
    struct PreparedHandoff: Decodable, Equatable {
        let provider_id: String?
        let provider_name: String?
        let window: String?
        let remaining_pct: Double?
        let switch_to_id: String?
        let switch_to_name: String?
        let prompt: String?
        let reason: String?
    }
    struct SavingsSummary: Decodable {
        let total_saved_tokens: Int?
        let total_saved_pct: Double?
        let today_saved_tokens: Int?
        let today_saved_pct: Double?
        let rtk_saved_tokens: Int?
        let rtk_filtered_pct: Double?
        let rtk_global_pct: Double?
        let rtk_bypass_proxy_pct: Double?
        let rtk_today_saved: Int?
        let rtk_today_pct: Double?
        let rtk_today_bypass_pct: Double?
        let rtk_bypass_alert: Bool?
        let measured_rtk: MeasuredRtk?
        let estimated_local: EstimatedLocal?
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
        let reset_expired: Bool?
        let resets_at: Int?
    }
    struct GpuInfo: Decodable {
        let available: Bool?
        let name: String?
        let utilization_pct: Double?
        let vram_used_mb: Int?
        let vram_total_mb: Int?
        let source: String?
    }
    struct ActivityInfo: Decodable {
        let cpu_count: Int?
        let load_1m: Double?
        let load_pct: Double?
        let ram_used_gb: Double?
        let ram_total_gb: Double?
        let ram_used_pct: Double?
        let active_sessions_5h: Int?
        let live_providers_15m: Int?
        let active_providers_5h: Int?
        let most_recent_provider_id: String?
        let most_recent_provider_name: String?
        let most_recent_age_s: Int?
        let heavy_load: Bool?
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
        let is_custom: Bool?
        let last_activity_age_s: Int?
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
        let is_fresh: Bool?
        let switch_to_id: String?
        let switch_to_name: String?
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
        let custom: Bool?
        let is_symlink: Bool?
        let description: String?
        let body: String?
    }

    let schema_version: String?
    let generated_at: String?
    let active_provider_id: String?
    let active_provider_mode: String?
    let pinned_provider: String?
    let config: ConfigInfo?
    let git_context: GitContextInfo?
    let prepared_handoff: PreparedHandoff?
    let storage: StorageInfo?
    let gpu: GpuInfo?
    let activity: ActivityInfo?
    let speed: SpeedInfo?
    let clients: [ClientHealth]?
    let accelerators: [AcceleratorInfo]?
    let savings: SavingsSummary?
    let providers: [ProviderInfo]?
    let alerts: [AlertItem]?
    let compact_alerts: [CompactAlert]?
    var skills: [SkillItem]?
    var builtin_skills_count: Int?

    func mergingSkills(from previous: SnapshotV4?) -> SnapshotV4 {
        guard skills == nil, let prev = previous else { return self }
        var copy = self
        copy.skills = prev.skills
        copy.builtin_skills_count = prev.builtin_skills_count
        return copy
    }
}

// MARK: - Master Prompt Engine (0 AI cost, deterministic local rewrite)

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

struct PromptQuality {
    let score: Int
    let maxScore: Int
    let missing: [String]
    let hint: String

    static let empty = PromptQuality(score: 0, maxScore: 4, missing: [], hint: "")
}

struct ModelSuggestion: Equatable {
    let kind: String // "quota_failover" | "save_quota" | "upgrade_model"
    let providerId: String?
    let providerName: String?
    let model: String?
    let label: String
    let reason: String
}

struct MasterPromptAnalysis {
    let intent: String
    let tokensBefore: Int
    let tokensAfter: Int
    let savedTokens: Int
    let savedPct: Double
    let compactTokens: Int
    let compactSavedPct: Double
    let constraintsAdded: Int
    let appliedRules: [String]
    let quality: PromptQuality
    let rewritten: String
    let compactOnly: String

    static let empty = MasterPromptAnalysis(
        intent: "Général", tokensBefore: 0, tokensAfter: 0,
        savedTokens: 0, savedPct: 0, compactTokens: 0, compactSavedPct: 0,
        constraintsAdded: 0, appliedRules: [], quality: .empty, rewritten: "", compactOnly: ""
    )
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
        if matchesWord(text, #"\b(tva|avs|lpp|usam|co\s*art\.?\s*957|bilan|compte de r[ée]sultat|journal|factur\w*|salaires?|imp[ôo]t\w*|comptabilit\w*|amortissement\w*)\b"#) { return "Comptabilité" }
        if matchesWord(text, #"\b(test\w*|qa|recette|unitaire\w*|pytest|vitest|unittest)\b"#) { return "Test / QA" }
        if matchesWord(text, #"\b(audit|s[ée]curit\w*|revue|v[ée]rifi\w*|analys\w*)\b"#) { return "Audit" }
        if matchesWord(text, #"\b(recherch\w*|veille|source\w*|compar\w*|benchmark|trouve\w*|alternative\w*)\b"#) { return "Recherche" }
        if matchesWord(text, #"\b(email|e-mail|mail|courriel|message|r[ée]dig\w*|r[ée]ponse|lettre|post|newsletter)\b"#) { return "Rédaction" }
        if matchesWord(text, #"\b(commercialis\w*|vendre|vente|lancer|lancement|march[ée]|prix|tarif|mon[ée]tis\w*|client\w*|go[- ]to[- ]market|gtm|publi\w*|app store|mvp|produit)\b"#) { return "Produit" }
        if matchesWord(text, #"\b(plan|architect\w*|structure|roadmap|feuille de route|strat[ée]gi\w*|priorit\w*)\b"#) { return "Architecture" }
        if matchesWord(text, #"\b(cr[ée]e\w*|ajoute\w*|impl[ée]ment\w*|build|pr[ée]par\w*|install\w*|finir|finalis\w*|terminer|achev\w*|avancer|travailler sur|logiciel|application|app|site|code|refactor\w*|d[ée]ploy\w*|migr\w*)\b"#) { return "Dev" }
        if hasList { return "Multi-tâches" }
        return "Général"
    }

    private static func protectCodeSpans(_ text: String) -> (String, [String]) {
        guard let regex = try? NSRegularExpression(pattern: #"```[\s\S]*?```|`[^`\n]+`"#, options: []) else {
            return (text, [])
        }
        let ns = text as NSString
        let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return (text, []) }
        var saved: [String] = []
        var out = ""
        var cursor = 0
        for m in matches {
            if m.range.location > cursor {
                out += ns.substring(with: NSRange(location: cursor, length: m.range.location - cursor))
            }
            let idx = saved.count
            saved.append(ns.substring(with: m.range))
            out += "\u{0000}CODE\(idx)\u{0000}"
            cursor = m.range.location + m.range.length
        }
        if cursor < ns.length {
            out += ns.substring(from: cursor)
        }
        return (out, saved)
    }

    private static func restoreCodeSpans(_ text: String, _ saved: [String]) -> String {
        guard !saved.isEmpty else { return text }
        var out = text
        for (idx, chunk) in saved.enumerated() {
            out = out.replacingOccurrences(of: "\u{0000}CODE\(idx)\u{0000}", with: chunk)
        }
        return out
    }

    private static func normalizePunctuation(_ text: String) -> String {
        text.components(separatedBy: .newlines).compactMap { rawLine -> String? in
            var line = rawLine.replacingOccurrences(of: #"[ \t]{2,}"#, with: " ", options: .regularExpression)
            line = line.replacingOccurrences(of: #"\s+([,.;:!?])"#, with: "$1", options: .regularExpression)
            line = line.replacingOccurrences(of: #",\s*,+"#, with: ",", options: .regularExpression)
            line = line.replacingOccurrences(of: #"([:;.])\s*,"#, with: "$1", options: .regularExpression)
            line = line.trimmingCharacters(in: CharacterSet(charactersIn: " ,;\t"))
            line = line.replacingOccurrences(of: #"^[:;\s]+"#, with: "", options: .regularExpression)
            return line.isEmpty ? nil : line
        }.joined(separator: "\n")
    }

    static func assessQuality(_ raw: String, intent: String) -> PromptQuality {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .empty }
        let wordsCount = trimmed.split { $0.isWhitespace || $0.isNewline }.count
        let hasGoal = wordsCount >= 6 || matchesWord(trimmed, #"\b(fix|corrig\w*|cr[ée]e\w*|ajout\w*|modifi\w*|refactor\w*|audit\w*|v[ée]rifi\w*|analys\w*|expliqu\w*|compar\w*|pr[ée]par\w*|compact\w*|r[ée]dig\w*|test\w*|build|migr\w*|optimis\w*|am[ée]lior\w*|list\w*|synth[ée]tis\w*|calcul\w*|d[ée]ploy\w*|supprim\w*)\b"#)
        let hasContext = matchesWord(trimmed, #"(/[\w./-]+|`[^`]+`|\b[\w-]+\.(?:py|swift|ts|tsx|js|jsx|json|md|sql|css|html|yml|yaml|toml|sh)\b|https?://|\b(usage[- ]control|openbot|codex|claude|gemini|opencode|t3|cursor|vscode|github|docker|postgres|react|next|python|swift|rust)\b)"#)
        let hasConstraint = matchesWord(trimmed, #"\b(sans|ne pas|z[ée]ro|minimal\w*|max\s*\d+|court\w*|concis\w*|pr[ée]serv\w*|lecture seule|uniquement|seulement|compatible|en fran[çc]ais|en anglais|pas de|limité|borné|budget|co[ûu]t|push|commit|karpathy|ponytail|pocock|kowalski)\b"#)
        let hasProof = matchesWord(trimmed, #"\b(test\w*|preuve\w*|capture\w*|v[ée]rifi\w*|valide\w*|pass|fail|diff|tableau|liste|json|markdown|bilan|avant/apr[èe]s|résultat|mesur\w*|fichier:ligne|verdict|crit[èe]re\w*|format)\b"#)
        var missing: [String] = []
        if !hasGoal { missing.append("action") }
        if !hasContext { missing.append(intent == "Handoff" ? "branche/SHA" : "cible") }
        if !hasConstraint { missing.append("contrainte") }
        if !hasProof { missing.append("preuve") }
        let score = (hasGoal ? 1 : 0) + (hasContext ? 1 : 0) + (hasConstraint ? 1 : 0) + (hasProof ? 1 : 0)
        let hint = missing.isEmpty ? "Complet" : "Ajoute : " + missing.prefix(2).joined(separator: ", ")
        return PromptQuality(score: score, maxScore: 4, missing: missing, hint: hint)
    }

    static func suggestModel(raw: String, analysis: MasterPromptAnalysis, providers: [SnapshotV4.ProviderInfo]) -> ModelSuggestion? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !providers.isEmpty else { return nil }
        let active = providers.first(where: { $0.is_active == true }) ?? providers.first
        let healthyAlts = providers.filter {
            $0.id != active?.id
            && $0.status != "detected"
            && $0.status != "idle"
            && $0.low_remaining_alert != true
            && (($0.min_remaining_pct ?? 100.0) > 15.0)
        }

        // 1. Active provider low on quota: always suggest failover if healthy alt exists
        if active?.low_remaining_alert == true, let best = healthyAlts.max(by: {
            let lRem = $0.min_remaining_pct ?? 50.0
            let rRem = $1.min_remaining_pct ?? 50.0
            if lRem != rRem { return lRem < rRem }
            return ($0.tok_per_sec ?? 0) < ($1.tok_per_sec ?? 0)
        }) {
            let remLabel = best.min_remaining_pct.map { " · \(Int(round($0))) %" } ?? ""
            return ModelSuggestion(
                kind: "quota_failover",
                providerId: best.id,
                providerName: best.name,
                model: best.model,
                label: "Quota bas · basculer vers \(shortLabel(best.name))\(remLabel)",
                reason: "Fournisseur actif sous 10 % restant"
            )
        }

        guard !trimmed.isEmpty, analysis.tokensBefore >= 4 else { return nil }
        let lower = trimmed.lowercased()
        let isCritical = ["Audit", "Architecture", "Comptabilité"].contains(analysis.intent)
            || matchesWord(lower, #"\b(contre-audit|migration|multi-agent|protocole|s[ée]curit[ée]|vuln[ée]rabilit[ée]|critique)\b"#)
        let isQuick = analysis.intent == "Général" || analysis.intent == "Rédaction" || analysis.tokensAfter <= 16

        // 2. Quick task while a much faster healthy alternative exists
        if isQuick && !isCritical,
           let fastAlt = healthyAlts.max(by: { ($0.tok_per_sec ?? 0) < ($1.tok_per_sec ?? 0) }),
           let fastTps = fastAlt.tok_per_sec, fastTps >= 40.0 {
            let actTps = active?.tok_per_sec ?? 0.0
            if actTps == 0.0 || fastTps >= actTps * 2.0 {
                let modelTxt = (fastAlt.model?.isEmpty == false && fastAlt.model != "—") ? fastAlt.model! : shortLabel(fastAlt.name)
                return ModelSuggestion(
                    kind: "save_quota",
                    providerId: fastAlt.id,
                    providerName: fastAlt.name,
                    model: fastAlt.model,
                    label: "Tâche rapide · \(modelTxt) (\(Int(round(fastTps))) t/s)",
                    reason: "Suffisant pour une demande courte"
                )
            }
        }

        // 3. Complex/critical task: highlight strongest healthy provider if different
        if isCritical {
            let order = ["claude", "openai", "gemini", "opencode"]
            let pool = ([active].compactMap { $0 } + healthyAlts).filter { $0.low_remaining_alert != true }
            if let best = order.compactMap({ pid in pool.first(where: { $0.id == pid }) }).first,
               best.id != active?.id {
                let modelTxt = (best.model?.isEmpty == false && best.model != "—") ? best.model! : shortLabel(best.name)
                return ModelSuggestion(
                    kind: "upgrade_model",
                    providerId: best.id,
                    providerName: best.name,
                    model: best.model,
                    label: "Tâche critique · \(modelTxt)",
                    reason: "\(analysis.intent) complexe"
                )
            }
        }
        return nil
    }

    private static func shortLabel(_ name: String) -> String {
        name.replacingOccurrences(of: "Google · ", with: "")
            .replacingOccurrences(of: "Anthropic · ", with: "")
            .replacingOccurrences(of: " (AGY)", with: "")
    }

    static func formatAge(_ seconds: Int?) -> String {
        guard let s = seconds, s >= 0 else { return "—" }
        if s < 90 { return "En direct" }
        let mins = s / 60
        if mins < 60 { return "Il y a \(mins) min" }
        let hrs = mins / 60
        if hrs < 24 { return "Il y a \(hrs) h" }
        return "Il y a \(hrs / 24) j"
    }

    private static let cavemanPatterns: [(String, String)] = [
        (#"(?i)\b(qui est|qui sont|c['’]est|il y a|est-ce que|ce que|cela va|ça va|that is|there is|in order to)\b\s*"#, ""),
        (#"(?i)\b(de la|de l['’]|des|du|au|aux|le|la|les|un|une|the|a|an)\b\s+"#, ""),
        (#"(?i)\bl['’]"#, ""),
    ]

    private static func applyCavemanLine(_ line: String) -> String {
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

    private static let legacyAntiPatterns: [String] = [
        #"(?i)\b(tu es un expert mondial(?: en [^,.;:\n]+)?)[,.;:\s]*"#,
        #"(?i)\b(tu es un expert(?: en [^,.;:\n]+)?)[,.;:\s]*"#,
        #"(?i)\b(agis comme un [^,.;:\n]+)[,.;:\s]*"#,
        #"(?i)\b(act as an? [^,.;:\n]+expert[^,.;:\n]*)[,.;:\s]*"#,
        #"(?i)\b(pense étape par étape|réfléchis étape par étape|think step by step|prends une grande inspiration|take a deep breath)(?:\s+et\b)?[,.;:!?\s]*"#,
        #"(?i)\b(sois extrêmement précis et rigoureux|ne fais aucune erreur)[,.;:!?\s]*"#,
    ]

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

    static func analyzeAndRewrite(
        _ raw: String,
        config: MasterPromptConfig = .default,
        gitContext: SnapshotV4.GitContextInfo? = nil,
        attachedSkillName: String? = nil
    ) -> MasterPromptAnalysis {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .empty }

        let tokensBefore = estTokens(trimmed)
        let intent = detectIntent(trimmed)
        let quality = assessQuality(trimmed, intent: intent)
        var rules: [String] = []
        let (protected, codeSpans) = protectCodeSpans(trimmed)
        var working = protected

        var removedAntiPattern = false
        for pat in legacyAntiPatterns {
            let next = working.replacingOccurrences(of: pat, with: "", options: .regularExpression)
            if next != working {
                removedAntiPattern = true
                working = next
            }
        }
        if removedAntiPattern { rules.append("Anti-patterns retirés") }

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

        working = normalizePunctuation(working)

        // Preserve line breaks while calming accidental ALL-CAPS words (code spans untouched)
        var calmedCaps = false
        let normalizedLines = working.components(separatedBy: .newlines).map { rawLine -> String in
            let words = rawLine.components(separatedBy: .whitespaces)
            return words.map { w -> String in
                if w.contains("\u{0000}CODE") { return w }
                let letters = w.filter { $0.isLetter }
                if letters.count >= 4 && letters == letters.uppercased() && !allowedAcronyms.contains(letters) {
                    calmedCaps = true
                    return w.lowercased()
                }
                return w
            }.joined(separator: " ")
        }
        if calmedCaps {
            working = normalizedLines.joined(separator: "\n")
            rules.append("Ton calibré")
        }

        working = restoreCodeSpans(working, codeSpans)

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
        if removedDup { rules.append("Doublons retirés") }

        let isCaveman = config.caveman || config.mode == .caveman
        let processedLines = isCaveman ? cleanLines.map { applyCavemanLine($0) }.filter { !$0.isEmpty } : cleanLines
        if isCaveman && processedLines != cleanLines {
            rules.append("Caveman")
        }

        let rawCompact = processedLines.joined(separator: "\n")
        let compactOnly = rawCompact.isEmpty || estTokens(rawCompact) > tokensBefore ? trimmed : rawCompact

        let lower = compactOnly.lowercased()
        let hasExplicitDiscipline = lower.contains("karpathy") || lower.contains("pocock") || lower.contains("ponytail")
            || lower.contains("kowalski")

        var rewritten = compactOnly
        var constraintsAdded = 0
        if config.mode == .structured {
            let compiled = structuredBrief(
                compactOnly: compactOnly,
                intent: intent,
                config: config,
                gitContext: gitContext,
                skillName: attachedSkillName
            )
            rewritten = compiled.text
            constraintsAdded = compiled.constraintsAdded
            rules.append("Contrat (\(constraintsAdded))")
        } else if processedLines.count >= 3 {
            let head = processedLines[0]
            let capped = head.prefix(1).uppercased() + head.dropFirst()
            let rest = processedLines.dropFirst().map { $0.hasPrefix("-") ? $0 : "- \($0)" }.joined(separator: "\n")
            rewritten = "\(capped)\n\(rest)"
            rules.append("Liste concise")
        } else if let first = processedLines.first, !first.isEmpty {
            let capped = first.prefix(1).uppercased() + first.dropFirst()
            rewritten = processedLines.count == 2 ? "\(capped)\n\(processedLines[1])" : capped
        }

        let isActionable = config.mode != .structured && tokensBefore >= 36 && intent != "Général"
        if !hasExplicitDiscipline && isActionable {
            var parts: [String] = []
            if config.optimumFrontier { parts.append("OF (faits≠hypothèses, 0 push/install/coût sans GO)") }
            if config.karpathy { parts.append("Karpathy (hypothèses, patch minimal)") }
            if config.pocock { parts.append("Pocock (reproduire→test→preuve)") }
            if config.ponytail { parts.append("Ponytail (minimum complet)") }
            if config.kowalski || intent == "UI / UX" { parts.append("Kowalski (UI sobre, contraste, capture)") }
            if isCaveman { parts.append("Sortie caveman (0 blabla, faits+code)") }
            if !parts.isEmpty {
                rewritten += "\nRègles : " + parts.joined(separator: " · ") + "."
                rules.append("Règles (\(parts.count))")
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
            constraintsAdded: constraintsAdded,
            appliedRules: rules,
            quality: quality,
            rewritten: rewritten,
            compactOnly: compactOnly
        )
    }

    static func structuredBrief(
        compactOnly: String,
        intent: String,
        config: MasterPromptConfig,
        gitContext: SnapshotV4.GitContextInfo? = nil,
        skillName: String? = nil
    ) -> (text: String, constraintsAdded: Int) {
        let trimmed = compactOnly.trimmingCharacters(in: .whitespacesAndNewlines)
        let goal = trimmed.isEmpty ? "" : (trimmed.prefix(1).uppercased() + trimmed.dropFirst())
        let contract: (rule: String, output: String) = {
            switch intent {
            case "Correctif":
                return ("Cause racine → patch minimal isolé → test ciblé PASS.", "fichier:ligne, avant/après, commande vérifiée, cas non couvert.")
            case "UI / UX":
                return ("Typographie nette, contraste lisible, zéro surcharge (unslop), responsive.", "composants modifiés, contrôle clair/sombre, capture si dispo.")
            case "Audit":
                return ("Lecture seule stricte : aucune édition ni commande destructive.", "constats classés (fichier:ligne), risque concret, verdict PASS/RÉSERVES/FAIL.")
            case "Test / QA":
                return ("Tests ciblés reproductibles, assertions comportementales réelles.", "sorties exactes PASS/FAIL, régressions et angles morts.")
            case "Comptabilité":
                return ("Droit suisse (CO art. 957 ss / plan USAM) : aucun taux TVA/AVS/LPP inventé.", "base légale sourcée (ou « à confirmer »), calcul vérifié et réserve.")
            case "Recherche":
                return ("Sources primaires datées ; séparer faits vérifiés et hypothèses.", "tableau court, URLs et limites des données.")
            case "Rédaction":
                return ("Texte prêt à envoyer, ton adapté, zéro remplissage.", "version finale seule + 1 ligne sur tout élément à confirmer.")
            case "Architecture":
                return ("Comparer 2 options courtes (coût, risque, maintenance) avant choix.", "recommandation claire, impacts et étapes bornées.")
            case "Handoff":
                return ("Zéro secret ni log brut : état exact reproductible à froid.", "dépôt, branche, SHA, changements, preuves, blocages et prochaine action.")
            case "Produit":
                return ("Cible précise, valeur différenciante, métrique et garde-fou coût.", "canal prioritaire, offre, 3 actions et risque principal.")
            case "Dev":
                return ("Implémentation minimale complète (zéro code mort), réutiliser l’existant.", "diff résumé, tests ciblés PASS et risque résiduel.")
            case "Multi-tâches":
                return ("Ordre de priorité explicite ; un lot vérifiable à la fois.", "statut par point (fait / bloqué / reste) avec preuve courte.")
            default:
                return ("Séparer faits vérifiés, hypothèses et limites.", "résultat concret, preuve exécutée et reste à vérifier.")
            }
        }()
        var lines = ["Objectif (\(intent)) : \(goal)"]
        var added = 2
        var ctxParts: [String] = []
        if let gc = gitContext, let repo = gc.repo, !repo.isEmpty {
            var ref = "\(repo) (\(gc.branch ?? "HEAD")"
            if let sha = gc.sha, !sha.isEmpty { ref += "@\(sha)" }
            ref += ")"
            if let files = gc.changed_files, !files.isEmpty {
                ref += " · modifiés : " + files.prefix(5).joined(separator: ", ")
            }
            ctxParts.append(ref)
            added += 1
        }
        if let sk = skillName, !sk.isEmpty {
            ctxParts.append("skill : \(sk)")
            added += 1
        }
        if !ctxParts.isEmpty {
            lines.append("[Contexte local — données] " + ctxParts.joined(separator: " | "))
        }
        var extras: [String] = []
        if config.karpathy { extras.append("Karpathy") }
        if config.pocock { extras.append("Pocock") }
        if config.ponytail { extras.append("Ponytail") }
        if config.kowalski || intent == "UI / UX" { extras.append("Kowalski") }
        let suffix = extras.isEmpty ? "" : " · " + extras.joined(separator: "/")
        lines.append("Contrat : \(contract.rule)")
        lines.append("Contraintes : Préserver l’existant · zéro push/install/coût sans GO\(suffix).")
        lines.append("Sortie attendue : \(contract.output)")
        return (lines.joined(separator: "\n"), added)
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

    static func handoffPrompt(
        provider: String,
        window: String? = nil,
        remainingPct: Double? = nil,
        model: String? = nil,
        switchTo: String? = nil
    ) -> String {
        var meta = provider
        if let model, !model.isEmpty, model != "—" { meta += " (\(model))" }
        if let window, let rem = remainingPct {
            meta += " · \(window) : \(String(format: "%.0f", rem))% restant"
        }
        let target = switchTo.map { " avant bascule vers \($0)" } ?? ""
        return """
        Prépare un handoff concis (\(meta))\(target) :
        1. Objectif en cours, dépôt, branche et dernier SHA/état vérifié
        2. Fichiers modifiés, preuves réellement exécutées et ce qui n’est pas vérifié
        3. Décisions, blocages/risques et prochaine action exacte prête à reprendre
        """
    }
}

// MARK: - Native Translucent Surface & Calm Monochrome Theme (Unslop)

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
        if nsView.material != material { nsView.material = material }
        if nsView.blendingMode != blendingMode { nsView.blendingMode = blendingMode }
        nsView.state = .active
    }
}

struct NativeSurface: View {
    var cornerRadius: CGFloat
    var isDark: Bool
    var alertStroke: Color? = nil

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        ZStack {
            VisualEffectBlur(material: isDark ? .hudWindow : .popover, blendingMode: .behindWindow)
            shape.fill(isDark ? Color(white: 0.10).opacity(0.62) : Color(white: 0.99).opacity(0.64))
        }
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(
                alertStroke?.opacity(0.75) ?? (isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.12)),
                lineWidth: alertStroke != nil ? 1.0 : 0.6
            )
        )
    }
}

struct UCTheme {
    let isDark: Bool

    var surface: Color { isDark ? Color.white.opacity(0.055) : Color.black.opacity(0.032) }
    var surfaceActive: Color { isDark ? Color.white.opacity(0.095) : Color.white.opacity(0.72) }
    var inputBg: Color { isDark ? Color.black.opacity(0.26) : Color.white.opacity(0.72) }
    var chip: Color { isDark ? Color.white.opacity(0.075) : Color.black.opacity(0.055) }
    var chipStrong: Color { isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.095) }
    var divider: Color { isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.08) }
    var border: Color { isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.11) }
    var track: Color { isDark ? Color.white.opacity(0.12) : Color.black.opacity(0.09) }

    var ink: Color { isDark ? Color(white: 0.96) : Color(white: 0.08) }
    var inkSecondary: Color { isDark ? Color(white: 0.70) : Color(white: 0.30) }
    var inkTertiary: Color { isDark ? Color(white: 0.50) : Color(white: 0.46) }

    var positive: Color { isDark ? Color(red: 0.25, green: 0.80, blue: 0.55) : Color(red: 0.06, green: 0.48, blue: 0.28) }
    var warning: Color { isDark ? Color(red: 0.95, green: 0.67, blue: 0.22) : Color(red: 0.70, green: 0.36, blue: 0.02) }
    var danger: Color { isDark ? Color(red: 0.95, green: 0.35, blue: 0.36) : Color(red: 0.76, green: 0.14, blue: 0.16) }

    var primaryBg: Color { isDark ? Color(white: 0.95) : Color(white: 0.10) }
    var primaryFg: Color { isDark ? Color(white: 0.08) : Color.white }
}

// MARK: - Subtle Tactile Button Style & Slim Progress Bar (No GeometryReader Thrash)

struct PressScaleStyle: ButtonStyle {
    var scale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1.0)
            .opacity(configuration.isPressed ? 0.88 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct SlimProgressBar: View {
    let fraction: Double
    let color: Color
    let trackColor: Color
    var height: CGFloat = 4

    var body: some View {
        let clamped = max(0.0, min(1.0, fraction))
        Capsule(style: .continuous)
            .fill(trackColor)
            .frame(height: height)
            .overlay(
                Capsule(style: .continuous)
                    .fill(color)
                    .scaleEffect(x: max(0.02, clamped), y: 1.0, anchor: .leading),
                alignment: .leading
            )
            .clipShape(Capsule(style: .continuous))
    }
}

// MARK: - Cached Provider Logos (Zero Disk I/O per Redraw)

struct ProviderLogoView: View {
    let providerId: String
    var isDark: Bool = true
    var size: CGFloat = 18

    private static var cache: [String: NSImage] = [:]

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
        if let hit = Self.cache[fname] { return hit }
        var loaded: NSImage?
        if let res = Bundle.main.resourceURL?.appendingPathComponent("providers").appendingPathComponent(fname) {
            loaded = NSImage(contentsOf: res)
        }
        if loaded == nil {
            let devPath = Bundle.main.bundleURL
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .appendingPathComponent("assets/providers")
                .appendingPathComponent(fname)
            loaded = NSImage(contentsOf: devPath)
        }
        if let img = loaded {
            Self.cache[fname] = img
        }
        return loaded
    }

    var body: some View {
        if let img = loadLogoImage() {
            Image(nsImage: img)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
        } else {
            let ch = String(providerId.prefix(1)).uppercased()
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                    .fill(Color.gray.opacity(0.22))
                Text(ch.isEmpty ? "A" : ch)
                    .font(.system(size: size * 0.50, weight: .bold, design: .rounded))
                    .foregroundColor(isDark ? .white : .black)
            }
            .frame(width: size, height: size)
        }
    }
}

// MARK: - ViewModel (Narrow Published Updates + Cached Prompt Analysis)

final class UsageControlVM: ObservableObject {
    @Published var snapshot: SnapshotV4? {
        didSet {
            recomputeAnalysis()
            if let ph = snapshot?.prepared_handoff {
                if preparedHandoff != ph && !dismissedHandoffKeys.contains("\(ph.provider_id ?? "")-\(ph.window ?? "")") {
                    preparedHandoff = ph
                }
            }
        }
    }
    @Published var drawerOpen: Bool = false
    @Published var settingsOpen: Bool = false
    @Published var selectedTab: Int = 0 // 0: Prompt, 1: Quotas, 2: Économies, 3: Skills
    @Published var targetAppName: String = UserDefaults.standard.string(forKey: "uc_target_app") ?? "Auto (IA)"
    @Published var activeHostAppName: String = "OpenBot"
    @Published var pinnedEverywhere: Bool = UserDefaults.standard.bool(forKey: "uc_pinned_everywhere")
    @Published var appearanceMode: AppearanceMode = AppearanceMode(rawValue: UserDefaults.standard.string(forKey: "uc_appearance_mode") ?? "auto") ?? .auto
    @Published var draftPrompt: String = "" {
        didSet { recomputeAnalysis() }
    }
    @Published var attachedSkillName: String? = nil {
        didSet { recomputeAnalysis() }
    }
    @Published private(set) var analysis: MasterPromptAnalysis = .empty
    @Published private(set) var modelSuggestion: ModelSuggestion? = nil
    @Published var preparedHandoff: SnapshotV4.PreparedHandoff? = nil
    private var dismissedHandoffKeys = Set<String>()
    @Published var sessionEstimatedSavedTokens: Int = 0
    @Published var sessionActionsCount: Int = 0
    @Published var settingsFeedback: String = ""
    @Published var promptFeedback: String = ""
    @Published var skillImportFeedback: String = ""
    @Published var skillSearch: String = ""
    @Published var skillFilter: String = "all"
    @Published var lang: String = {
        let saved = UserDefaults.standard.string(forKey: "uc_lang") ?? "en"
        return (saved == "fr") ? "fr" : "en"
    }()
    @Published var isBusy: Bool = false
    @Published var isRefreshing: Bool = false
    @Published var hasAccessibility: Bool = AXIsProcessTrusted()

    var isFR: Bool { lang == "fr" }
    func L(_ en: String, _ fr: String) -> String { isFR ? fr : en }

    @Published var mpMode: MasterPromptMode = MasterPromptMode(rawValue: UserDefaults.standard.string(forKey: "uc_mp_mode") ?? "compact") ?? .compact {
        didSet {
            UserDefaults.standard.set(mpMode.rawValue, forKey: "uc_mp_mode")
            mpCaveman = (mpMode == .caveman)
            recomputeAnalysis()
        }
    }
    @Published var mpCaveman: Bool = UserDefaults.standard.bool(forKey: "uc_mp_caveman") {
        didSet {
            UserDefaults.standard.set(mpCaveman, forKey: "uc_mp_caveman")
            recomputeAnalysis()
        }
    }
    @Published var mpOptimumFrontier: Bool = (UserDefaults.standard.object(forKey: "uc_mp_of") as? Bool) ?? true {
        didSet { UserDefaults.standard.set(mpOptimumFrontier, forKey: "uc_mp_of"); recomputeAnalysis() }
    }
    @Published var mpKarpathy: Bool = (UserDefaults.standard.object(forKey: "uc_mp_karpathy") as? Bool) ?? true {
        didSet { UserDefaults.standard.set(mpKarpathy, forKey: "uc_mp_karpathy"); recomputeAnalysis() }
    }
    @Published var mpPocock: Bool = (UserDefaults.standard.object(forKey: "uc_mp_pocock") as? Bool) ?? true {
        didSet { UserDefaults.standard.set(mpPocock, forKey: "uc_mp_pocock"); recomputeAnalysis() }
    }
    @Published var mpPonytail: Bool = (UserDefaults.standard.object(forKey: "uc_mp_ponytail") as? Bool) ?? true {
        didSet { UserDefaults.standard.set(mpPonytail, forKey: "uc_mp_ponytail"); recomputeAnalysis() }
    }
    @Published var mpKowalski: Bool = UserDefaults.standard.bool(forKey: "uc_mp_kowalski") {
        didSet { UserDefaults.standard.set(mpKowalski, forKey: "uc_mp_kowalski"); recomputeAnalysis() }
    }

    var onToggleDrawer: (() -> Void)?
    var onSelectTargetApp: ((String) -> Void)?
    var onSelectProvider: ((String) -> Void)?
    var onTogglePin: (() -> Void)?
    var onSetAppearance: ((AppearanceMode) -> Void)?
    var onNudge: ((CGFloat) -> Void)?
    var onResetPosition: (() -> Void)?
    var onRefresh: ((Bool, Bool) -> Void)? // (forceSlowCache, includeSkills)
    var onToggleSkill: ((String) -> Void)?
    var onSendToTargetApp: ((String, Bool) -> Void)?
    var onRecordPromptStat: ((Int, Int, String) -> Void)?
    var onRequestAccessibility: (() -> Void)?
    var onSaveConfig: (([String: Any]) -> Void)?
    var onSaveProvider: (([String: Any]) -> Void)?
    var onDeleteProvider: ((String) -> Void)?
    var onSaveSkill: (([String: Any]) -> Void)?
    var onDeleteSkill: ((String) -> Void)?
    var onImportSkillLocal: ((String) -> Void)?
    var onImportSkillGit: ((String) -> Void)?

    var onShowProviderMenu: (() -> Void)?

    var alertThresholdPct: Double {
        snapshot?.config?.alert_threshold_pct ?? 10.0
    }

    var compactThresholdPct: Double {
        snapshot?.config?.compact_threshold_pct ?? 75.0
    }

    func recordSessionAction(before: Int, after: Int, intent: String) {
        let delta = max(0, before - after)
        sessionEstimatedSavedTokens += delta
        sessionActionsCount += 1
        onRecordPromptStat?(before, after, intent)
    }

    func executePreparedHandoff() {
        guard let ph = preparedHandoff else { return }
        if let txt = ph.prompt, !txt.isEmpty {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(txt, forType: .string)
        }
        if let targetId = ph.switch_to_id, !targetId.isEmpty {
            onSelectProvider?(targetId)
            promptFeedback = "Bascule vers \(shortName(ph.switch_to_name ?? targetId)) · Handoff copié."
        } else {
            promptFeedback = "Handoff copié dans le presse-papiers."
        }
        dismissedHandoffKeys.insert("\(ph.provider_id ?? "")-\(ph.window ?? "")")
        preparedHandoff = nil
    }

    func dismissPreparedHandoff() {
        if let ph = preparedHandoff {
            dismissedHandoffKeys.insert("\(ph.provider_id ?? "")-\(ph.window ?? "")")
        }
        preparedHandoff = nil
    }

    private func recomputeAnalysis() {
        let cfg = MasterPromptConfig(
            mode: mpMode,
            caveman: mpCaveman || mpMode == .caveman,
            optimumFrontier: mpOptimumFrontier,
            karpathy: mpKarpathy,
            pocock: mpPocock,
            ponytail: mpPonytail,
            kowalski: mpKowalski
        )
        analysis = MasterPromptEngine.analyzeAndRewrite(
            draftPrompt,
            config: cfg,
            gitContext: snapshot?.git_context,
            attachedSkillName: attachedSkillName
        )
        recomputeSuggestion()
    }

    private func recomputeSuggestion() {
        modelSuggestion = MasterPromptEngine.suggestModel(
            raw: draftPrompt,
            analysis: analysis,
            providers: snapshot?.providers ?? []
        )
    }

    var hasMultipleProviders: Bool {
        (snapshot?.providers?.count ?? 0) > 1
    }

    var suggestedSwitchTarget: SnapshotV4.ProviderInfo? {
        guard let act = activeProvider else { return nil }
        return (snapshot?.providers ?? []).first {
            $0.id != act.id && $0.status == "active" && $0.low_remaining_alert != true
        }
    }

    func prepareHandoff(for provider: SnapshotV4.ProviderInfo? = nil, insertIntoPrompt: Bool = true) {
        let target = provider ?? activeProvider
        let qWin = target?.windows?.first(where: { $0.is_quota == true })
        let switchAlt = (snapshot?.providers ?? []).first {
            $0.id != target?.id && $0.status == "active" && $0.low_remaining_alert != true
        }
        let hp = MasterPromptEngine.handoffPrompt(
            provider: shortName(target?.name ?? "Fournisseur"),
            window: qWin?.label,
            remainingPct: qWin?.remaining_pct ?? target?.min_remaining_pct,
            model: target?.model,
            switchTo: switchAlt.map { shortName($0.name) }
        )
        if insertIntoPrompt {
            draftPrompt = hp
            selectedTab = 0
            if !drawerOpen { onToggleDrawer?() }
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(hp, forType: .string)
            promptFeedback = "Handoff prêt et copié."
        } else {
            onSendToTargetApp?(hp, false)
            promptFeedback = "Prompt Handoff prêt."
        }
    }

    var canCompactHost: Bool {
        let host = (targetAppName == "Auto (IA)" || targetAppName == "App active") ? activeHostAppName : targetAppName
        return ["Codex", "T3 Code", "OpenBot", "Claude", "Cursor"].contains(host)
    }

    var activeProvider: SnapshotV4.ProviderInfo? {
        guard let list = snapshot?.providers else { return nil }
        return list.first(where: { $0.is_active == true }) ?? list.first
    }

    var activeLowAlert: SnapshotV4.AlertItem? {
        snapshot?.alerts?.first(where: { $0.is_active_provider == true })
    }

    var otherLowAlertsCount: Int {
        snapshot?.alerts?.filter { $0.is_active_provider != true }.count ?? 0
    }

    var activeCompactAlert: SnapshotV4.CompactAlert? {
        snapshot?.compact_alerts?.first(where: { $0.is_active_provider == true })
    }

    var otherMeasuredSpeedsLine: String? {
        let others = (snapshot?.providers ?? []).filter { ($0.tok_per_sec ?? 0) > 0 && $0.id != activeProvider?.id }
        guard !others.isEmpty else { return nil }
        return others.map {
            let label = $0.name
                .replacingOccurrences(of: "Anthropic · ", with: "")
                .replacingOccurrences(of: " Go", with: "")
            return "\(label) \(Int(round($0.tok_per_sec ?? 0)))"
        }.joined(separator: " · ") + " t/s"
    }

    var activeRuleCount: Int {
        [mpOptimumFrontier, mpKarpathy, mpPocock, mpPonytail, mpKowalski].filter { $0 }.count
    }

    var clientsHealthSummary: (ok: Int, total: Int)? {
        guard let clients = snapshot?.clients, !clients.isEmpty else { return nil }
        return (clients.filter { $0.score == 4 }.count, clients.count)
    }

    func shortName(_ name: String) -> String {
        name
            .replacingOccurrences(of: "Google · ", with: "")
            .replacingOccurrences(of: "Anthropic · ", with: "")
            .replacingOccurrences(of: " (AGY)", with: "")
    }

    func formatK(_ n: Int) -> String {
        if n >= 1_000_000 { return String(format: "%.2fM", Double(n) / 1_000_000.0) }
        if n >= 1_000 { return String(format: "%.1fk", Double(n) / 1_000.0) }
        return "\(n)"
    }
}

// MARK: - Minimal Floating Bar (460 x 38 — Calm, Unslop, 4 Clear Elements)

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

    private var t: UCTheme { UCTheme(isDark: isDark) }

    private var activeMetric: (value: String, window: String?) {
        guard let p = vm.activeProvider else { return ("—", nil) }
        if let alert = vm.activeLowAlert {
            return ("\(Int(round(alert.remaining_pct ?? 0)))%", alert.window ?? "5h")
        }
        if let qWin = p.windows?.first(where: { $0.is_quota == true }), let rem = qWin.remaining_pct {
            return ("\(Int(round(rem)))%", qWin.label)
        }
        if let ctx = p.context_pct {
            return ("\(Int(round(ctx)))%", "ctx")
        }
        if let sWin = p.windows?.first(where: { ($0.sessions ?? 0) > 0 }), let count = sWin.sessions {
            return ("\(count) sess", sWin.label)
        }
        return ("Actif", nil)
    }

    private var statusColor: Color {
        let thr = vm.alertThresholdPct
        if vm.activeLowAlert != nil { return t.danger }
        if let p = vm.activeProvider {
            if let qWin = p.windows?.first(where: { $0.is_quota == true }), let rem = qWin.remaining_pct {
                if rem <= thr { return t.danger }
                if rem <= thr + 5.0 { return t.warning }
            }
            if let ctx = p.context_pct, ctx >= vm.compactThresholdPct { return t.warning }
        }
        return t.ink
    }

    private var savingsText: String {
        if vm.sessionActionsCount > 0 && vm.sessionEstimatedSavedTokens > 0 {
            return "~\(vm.formatK(vm.sessionEstimatedSavedTokens)) sess."
        }
        let sav = vm.snapshot?.savings
        let rtk = sav?.measured_rtk
        let saved: Int = rtk?.today_saved ?? rtk?.total_saved ?? sav?.total_saved_tokens ?? 0
        let pctToday: Double? = rtk?.today_pct
        let pctGlobal: Double? = rtk?.global_pct ?? sav?.rtk_global_pct
        let pctFallback: Double = rtk?.filtered_pct ?? sav?.total_saved_pct ?? 0
        if saved <= 0 { return "RTK 0" }
        if let tp = pctToday, (rtk?.today_input ?? 0) > 0 {
            let lbl = vm.isFR ? "auj." : "today"
            return "-\(Int(round(tp)))% \(lbl) · \(vm.formatK(saved))"
        }
        let pct: Double = pctGlobal ?? pctFallback
        return "RTK -\(Int(round(pct)))% · \(vm.formatK(saved))"
    }

    private var loadBadgeText: String {
        let act = vm.snapshot?.activity
        if let ramPct = act?.ram_used_pct, ramPct >= 88.0 {
            return "RAM \(Int(round(ramPct)))%"
        }
        if let l1 = act?.load_1m {
            if let cores = act?.cpu_count, cores > 0 {
                return String(format: "Load %.0f/%dc", l1, cores)
            }
            return String(format: "Load %.0f", l1)
        }
        return "Charge"
    }

    var body: some View {
        let metric = activeMetric
        let col = statusColor
        let hostLabel = vm.targetAppName == "Auto (IA)" ? vm.activeHostAppName : vm.targetAppName
        let showSpeed = vm.snapshot?.config?.show_bar_speed ?? true
        let showSavings = vm.snapshot?.config?.show_bar_savings ?? true
        let showHost = vm.snapshot?.config?.show_bar_host ?? true
        let isLow = vm.activeLowAlert != nil

        HStack(spacing: 8) {
            // 1. Active provider + pure typographic metric (no green/red capsule slop)
            Button(action: onShowProviderMenu) {
                HStack(spacing: 5.5) {
                    ProviderLogoView(providerId: vm.activeProvider?.id ?? "gemini", isDark: isDark, size: 17)
                    Text(vm.shortName(vm.activeProvider?.name ?? "Aucun"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(t.ink)
                        .lineLimit(1)
                        .fixedSize()
                    if vm.hasMultipleProviders {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 7.5, weight: .semibold))
                            .foregroundColor(t.inkTertiary)
                    }
                    HStack(spacing: 2.5) {
                        if isLow {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 9))
                                .foregroundColor(t.danger)
                        }
                        Text(metric.value)
                            .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                            .foregroundColor(col)
                        if let w = metric.window {
                            Text(w)
                                .font(.system(size: 10, weight: .regular))
                                .foregroundColor(t.inkTertiary)
                        }
                    }
                    .fixedSize()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleStyle())
            .help(vm.hasMultipleProviders ? "Changer de fournisseur, compacter ou préparer un handoff" : "Fournisseur actif & actions session")

            if showSavings {
                Rectangle()
                    .fill(t.divider)
                    .frame(width: 0.6, height: 14)

                // 2. Live session savings OR measured RTK summary
                Button(action: {
                    vm.settingsOpen = false
                    vm.selectedTab = 2
                    if !vm.drawerOpen { vm.onToggleDrawer?() }
                }) {
                    Text(savingsText)
                        .font(.system(size: 11, weight: .medium).monospacedDigit())
                        .foregroundColor(t.inkSecondary)
                        .lineLimit(1)
                        .fixedSize()
                }
                .buttonStyle(PressScaleStyle())
                .help("Voir Mesuré (RTK) vs Estimé (~Prompt/Compact)")
            }

            if showSpeed, let tps = vm.snapshot?.speed?.tok_per_sec ?? vm.activeProvider?.tok_per_sec {
                Text("\(Int(round(tps))) t/s")
                    .font(.system(size: 10.5, weight: .regular).monospacedDigit())
                    .foregroundColor(t.inkTertiary)
                    .fixedSize()
            }

            Spacer(minLength: 4)

            // 3. Single sober contextual action (hairline border, zero filled red/green pills)
            if let ph = vm.preparedHandoff {
                Button(action: { vm.executePreparedHandoff() }) {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 9, weight: .semibold))
                        Text(ph.switch_to_name != nil ? "Basculer \(vm.shortName(ph.switch_to_name!)) + Handoff" : "Handoff prêt")
                            .font(.system(size: 10.5, weight: .semibold))
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 7.5)
                    .padding(.vertical, 3)
                    .foregroundColor(t.danger)
                    .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))
                    .fixedSize()
                }
                .buttonStyle(PressScaleStyle())
                .help("Bascule sans envoi auto et copie le handoff pré-préparé")
            } else if vm.activeCompactAlert != nil {
                Button(action: { vm.onSendToTargetApp?("/compact", vm.canCompactHost) }) {
                    Text("Compacter")
                        .font(.system(size: 10.5, weight: .medium))
                        .padding(.horizontal, 7.5)
                        .padding(.vertical, 3)
                        .foregroundColor(t.warning)
                        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))
                        .fixedSize()
                }
                .buttonStyle(PressScaleStyle())
            } else if vm.snapshot?.activity?.heavy_load == true {
                Button(action: {
                    vm.settingsOpen = false
                    vm.selectedTab = 1
                    if !vm.drawerOpen { vm.onToggleDrawer?() }
                }) {
                    Text(loadBadgeText)
                        .font(.system(size: 10, weight: .medium).monospacedDigit())
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 2.5)
                        .foregroundColor(t.warning)
                        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))
                        .fixedSize()
                }
                .buttonStyle(PressScaleStyle())
                .help("Charge système élevée : voir l’activité dans Quotas")
            } else if vm.otherLowAlertsCount > 0 {
                Button(action: {
                    vm.settingsOpen = false
                    vm.selectedTab = 1
                    if !vm.drawerOpen { vm.onToggleDrawer?() }
                }) {
                    Text("\(vm.otherLowAlertsCount) bas")
                        .font(.system(size: 10, weight: .medium).monospacedDigit())
                        .foregroundColor(t.inkSecondary)
                        .fixedSize()
                }
                .buttonStyle(PressScaleStyle())
                .help("Un autre fournisseur non actif est sous le seuil d’alerte")
            }

            // 4. Host app selector + drawer toggle
            if showHost {
                Button(action: onShowAnchorMenu) {
                    HStack(spacing: 3) {
                        Text(hostLabel)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(t.inkSecondary)
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 7.5, weight: .semibold))
                            .foregroundColor(t.inkTertiary)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleStyle())
                .help("Application d’ancrage")
            }

            Button(action: { vm.onToggleDrawer?() }) {
                Image(systemName: vm.drawerOpen ? "chevron.down" : "chevron.up")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(t.ink)
                    .frame(width: 24, height: 24)
                    .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(vm.drawerOpen ? t.border : Color.clear, lineWidth: 0.6))
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleStyle())
            .help("Ouvrir / fermer Usage-control")
        }
        .padding(.horizontal, 10)
        .frame(height: 38)
        .background(
            NativeSurface(
                cornerRadius: 11,
                isDark: isDark,
                alertStroke: nil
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

struct MiniBarSparkline: View {
    let values: [Double]
    var labels: [String] = []
    let barColor: Color
    let trackColor: Color
    var height: CGFloat = 22
    var sqrtScale: Bool = false

    var body: some View {
        let maxV = max(1.0, values.max() ?? 1.0)
        VStack(spacing: 2) {
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(Array(values.enumerated()), id: \.offset) { _, val in
                    let rawRatio = val / maxV
                    let scaled = (sqrtScale && val > 0) ? sqrt(rawRatio) : rawRatio
                    let ratio = val > 0 ? max(0.10, min(1.0, scaled)) : 0.06
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .fill(val > 0 ? barColor : trackColor)
                        .frame(maxWidth: .infinity)
                        .frame(height: height * ratio)
                }
            }
            .frame(height: height, alignment: .bottom)

            if labels.count == values.count && !labels.isEmpty {
                HStack(spacing: 3) {
                    ForEach(Array(labels.enumerated()), id: \.offset) { idx, lbl in
                        Text(lbl)
                            .font(.system(size: 8.5, weight: idx == labels.count - 1 ? .semibold : .regular).monospacedDigit())
                            .foregroundColor(idx == labels.count - 1 ? barColor : .secondary.opacity(0.75))
                            .frame(maxWidth: .infinity)
                    }
                }
            }
        }
    }
}

// MARK: - Calm, Spacious Cockpit Drawer (560 x 548 — Unslop Utility Design)

struct CockpitDrawerView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var vm: UsageControlVM
    @State private var showPreview: Bool = true
    @State private var showRules: Bool = false
    @State private var copiedInstallId: String? = nil

    // Settings form state (gear button — no permanent extra tab)
    @State private var cfgAlertPct: String = "10"
    @State private var cfgCompactPct: String = "75"
    @State private var cfgShowSpeed: Bool = true
    @State private var cfgShowSavings: Bool = true
    @State private var cfgShowHost: Bool = true
    @State private var cfgRepoPath: String = ""
    @State private var skName: String = ""
    @State private var skDesc: String = ""
    @State private var skBody: String = ""
    @State private var showSkillForm: Bool = false
    @State private var pvId: String = ""
    @State private var pvName: String = ""
    @State private var pvModel: String = ""
    @State private var pvWindow: String = "5h"
    @State private var pvRemaining: String = ""
    @State private var pvReset: String = ""
    @State private var showProviderForm: Bool = false
    @State private var showGitImportBar: Bool = false
    @State private var gitSkillUrl: String = ""

    private var isDark: Bool {
        switch vm.appearanceMode {
        case .dark: return true
        case .light: return false
        case .auto: return colorScheme == .dark
        }
    }

    private var t: UCTheme { UCTheme(isDark: isDark) }

    private var tabs: [(Int, String)] {
        [
            (0, "Prompt"),
            (1, "Quotas"),
            (2, vm.L("Savings", "Économies")),
            (3, "Skills"),
        ]
    }

    var body: some View {
        VStack(spacing: 0) {
            // Clean single-line header
            HStack(spacing: 8) {
                Text("Usage-control")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(t.ink)

                if let act = vm.activeProvider {
                    Button(action: { vm.onShowProviderMenu?() }) {
                        HStack(spacing: 4.5) {
                            ProviderLogoView(providerId: act.id, isDark: isDark, size: 13)
                            Text(vm.shortName(act.name))
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(t.inkSecondary)
                            if vm.hasMultipleProviders {
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 7.5, weight: .semibold))
                                    .foregroundColor(t.inkTertiary)
                            }
                        }
                        .padding(.horizontal, 7.5)
                        .padding(.vertical, 2.5)
                        .background(t.chip)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(PressScaleStyle())
                    .help(vm.hasMultipleProviders ? "Changer de fournisseur ou mode Auto" : "Fournisseur actif")
                }

                Spacer()

                Button(action: {
                    if !vm.settingsOpen { loadSettingsFromSnapshot() }
                    withAnimation(.easeOut(duration: 0.14)) { vm.settingsOpen.toggle() }
                }) {
                    Image(systemName: vm.settingsOpen ? "gearshape.fill" : "gearshape")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(vm.settingsOpen ? t.ink : t.inkSecondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleStyle())
                .help("Réglages (seuils, barre, skills & fournisseurs perso)")

                Button(action: { vm.onSetAppearance?(vm.appearanceMode.next) }) {
                    Image(systemName: vm.appearanceMode.icon)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(t.inkSecondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleStyle())
                .help("Apparence : \(vm.appearanceMode.label)")

                Button(action: { vm.onRefresh?(true, true) }) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(vm.isRefreshing ? t.ink : t.inkSecondary)
                        .rotationEffect(.degrees(vm.isRefreshing ? 360 : 0))
                        .animation(vm.isRefreshing ? .linear(duration: 0.7).repeatForever(autoreverses: false) : .default, value: vm.isRefreshing)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleStyle())
                .help("Actualiser toutes les mesures")

                Button(action: { vm.onToggleDrawer?() }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(t.inkSecondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressScaleStyle())
                .help("Fermer")
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 8)

            // Crisp segmented tabs
            HStack(spacing: 2) {
                ForEach(tabs, id: \.0) { idx, title in
                    let sel = !vm.settingsOpen && vm.selectedTab == idx
                    Button(action: {
                        withAnimation(.easeOut(duration: 0.14)) {
                            vm.settingsOpen = false
                            vm.selectedTab = idx
                        }
                        if idx == 3 && vm.snapshot?.skills == nil {
                            vm.onRefresh?(false, true)
                        }
                    }) {
                        Text(title)
                            .font(.system(size: 11.5, weight: sel ? .semibold : .medium))
                            .foregroundColor(sel ? t.ink : t.inkTertiary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .background(sel ? t.chipStrong : Color.clear)
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                    .buttonStyle(PressScaleStyle())
                }
                Spacer()
                if vm.settingsOpen {
                    Text(vm.L("Settings", "Réglages"))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(t.inkSecondary)
                        .padding(.trailing, 4)
                }
            }
            .padding(.horizontal, 13)
            .padding(.bottom, 9)

            Rectangle().fill(t.divider).frame(height: 0.6)

            // Body content
            Group {
                if vm.settingsOpen {
                    settingsView
                } else {
                    switch vm.selectedTab {
                    case 0: promptTab
                    case 1: quotasTab
                    case 2: savingsTab
                    case 3: skillsTab
                    default: promptTab
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .animation(.easeOut(duration: 0.14), value: vm.selectedTab)
            .animation(.easeOut(duration: 0.14), value: vm.settingsOpen)
        }
        .background(NativeSurface(cornerRadius: 14, isDark: isDark))
        .preferredColorScheme(vm.appearanceMode.swiftUIScheme)
    }

    // MARK: Tab 0 — Prompt

    private var promptTab: some View {
        let res = vm.analysis
        return VStack(alignment: .leading, spacing: 10) {
            // Mode segmented control + collapsible rules toggle
            HStack(spacing: 8) {
                HStack(spacing: 2) {
                    ForEach(MasterPromptMode.allCases, id: \.self) { m in
                        let active = vm.mpMode == m
                        Button(action: { vm.mpMode = m }) {
                            Text(m.label)
                                .font(.system(size: 11, weight: active ? .semibold : .medium))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3.5)
                                .background(active ? t.chipStrong : Color.clear)
                                .foregroundColor(active ? t.ink : t.inkTertiary)
                                .clipShape(RoundedRectangle(cornerRadius: 5.5, style: .continuous))
                        }
                        .buttonStyle(PressScaleStyle())
                    }
                }
                .padding(2)
                .background(t.chip)
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))

                Spacer()

                // Optional attached skill chip (builtin + perso)
                let attachableSkills = (vm.snapshot?.skills ?? []).filter { $0.builtin == true || $0.custom == true }
                if !attachableSkills.isEmpty {
                    Menu {
                        Button("Aucun skill") { vm.attachedSkillName = nil }
                        Divider()
                        ForEach(attachableSkills) { sk in
                            Button(sk.name) {
                                vm.attachedSkillName = sk.name
                                if vm.mpMode != .structured { vm.mpMode = .structured }
                            }
                        }
                    } label: {
                        HStack(spacing: 3.5) {
                            Text(vm.attachedSkillName ?? "Skill")
                                .font(.system(size: 10.5, weight: vm.attachedSkillName != nil ? .semibold : .medium))
                                .foregroundColor(vm.attachedSkillName != nil ? t.ink : t.inkSecondary)
                                .lineLimit(1)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 7.5))
                                .foregroundColor(t.inkTertiary)
                        }
                        .padding(.horizontal, 7.5)
                        .padding(.vertical, 4)
                        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .help("Attacher un skill au contrat de sortie (Compileur local)")
                }

                Button(action: {
                    withAnimation(.easeOut(duration: 0.14)) { showRules.toggle() }
                }) {
                    HStack(spacing: 4) {
                        Text("\(vm.L("Rules", "Règles")) \(vm.activeRuleCount)/5")
                            .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                        Image(systemName: showRules ? "chevron.up" : "chevron.down")
                            .font(.system(size: 8, weight: .semibold))
                    }
                    .foregroundColor(t.inkSecondary)
                    .padding(.horizontal, 7.5)
                    .padding(.vertical, 4)
                    .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(t.divider, lineWidth: 0.6))
                }
                .buttonStyle(PressScaleStyle())
                .help("Activer ou retirer les disciplines injectées")
            }

            if showRules {
                HStack(spacing: 5) {
                    ruleToggle("OF", isOn: $vm.mpOptimumFrontier)
                    ruleToggle("Karpathy", isOn: $vm.mpKarpathy)
                    ruleToggle("Pocock", isOn: $vm.mpPocock)
                    ruleToggle("Ponytail", isOn: $vm.mpPonytail)
                    ruleToggle("Kowalski", isOn: $vm.mpKowalski)
                    Spacer()
                }
            }

            // Input editor
            ZStack(alignment: .topLeading) {
                if vm.draftPrompt.isEmpty {
                    Text(vm.L("Paste or write your prompt here…", "Colle ou écris ton prompt ici…"))
                        .font(.system(size: 12.5))
                        .foregroundColor(t.inkTertiary)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 9)
                        .allowsHitTesting(false)
                }
                TextEditor(text: $vm.draftPrompt)
                    .font(.system(size: 12.5))
                    .foregroundColor(t.ink)
                    .scrollContentBackground(.hidden)
                    .padding(7)
            }
            .frame(height: showRules ? 88 : 108)
            .background(t.inputBg)
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(t.border, lineWidth: 0.7))
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

            // Honest live token delta + constraints added + prompt quality diagnostic row (monochrome typography)
            HStack(spacing: 7) {
                if res.tokensBefore > 0 {
                    Text("\(res.tokensBefore) → \(res.tokensAfter) tok")
                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        .foregroundColor(t.ink)

                    let pct = Int(round(res.savedPct))
                    let compactPct = Int(round(res.compactSavedPct))
                    let deltaParts: [String] = {
                        var parts: [String] = []
                        if pct > 0 { parts.append("-\(pct)%") }
                        else if compactPct > 0 { parts.append("bruit -\(compactPct)%") }
                        else if pct == 0 { parts.append("optimal") }
                        if res.constraintsAdded > 0 { parts.append("+\(res.constraintsAdded) contraintes") }
                        return parts
                    }()
                    Text("· " + deltaParts.joined(separator: " · "))
                        .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                        .foregroundColor(t.inkSecondary)
                        .lineLimit(1)

                    Text("· \(res.intent)")
                        .font(.system(size: 10.5))
                        .foregroundColor(t.inkTertiary)

                    Button(action: {
                        if !res.quality.missing.isEmpty && vm.mpMode != .structured {
                            vm.mpMode = .structured
                        }
                    }) {
                        Text(res.quality.missing.isEmpty ? "\(res.quality.score)/4" : "\(res.quality.score)/4 (+\(res.quality.missing.prefix(2).joined(separator: ", ")))")
                            .font(.system(size: 10, weight: .medium).monospacedDigit())
                            .foregroundColor(t.inkSecondary)
                            .lineLimit(1)
                    }
                    .buttonStyle(PressScaleStyle())
                    .help(res.quality.missing.isEmpty ? "Objectif, cible, contrainte et preuve présents" : "Clique pour compiler (Objectif / Contrat / Contraintes / Sortie)")
                } else {
                    let gitLabel = vm.snapshot?.git_context?.repo.map { " · Git: \($0)" } ?? ""
                    Text("Compileur local hors ligne · 0 coût IA\(gitLabel)")
                        .font(.system(size: 11))
                        .foregroundColor(t.inkTertiary)
                }
                Spacer()
                if res.tokensBefore > 0 {
                    Button(action: {
                        withAnimation(.easeOut(duration: 0.14)) { showPreview.toggle() }
                    }) {
                        Text(showPreview ? "Masquer" : "Aperçu")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(t.inkSecondary)
                    }
                    .buttonStyle(PressScaleStyle())
                }
            }

            // Dedicated non-destructive Handoff ready strip (never overwrites user draft)
            if let ph = vm.preparedHandoff {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 10.5))
                        .foregroundColor(t.danger)
                    Text("\(vm.shortName(ph.provider_name ?? "")) \(Int(round(ph.remaining_pct ?? 0)))% (\(ph.window ?? "")) · Handoff prêt")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(t.ink)
                        .lineLimit(1)
                    Spacer()
                    Button(action: { vm.executePreparedHandoff() }) {
                        Text(ph.switch_to_name != nil ? "Basculer \(vm.shortName(ph.switch_to_name!)) + Handoff" : "Copier Handoff")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(t.danger)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))
                    }
                    .buttonStyle(PressScaleStyle())
                    Button(action: { vm.dismissPreparedHandoff() }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 9))
                            .foregroundColor(t.inkTertiary)
                    }
                    .buttonStyle(PressScaleStyle())
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))
            } else if let sug = vm.modelSuggestion {
                // Conditional model suggestion strip (monochrome hairline, semantic text only on low quota)
                let isAlert = sug.kind == "quota_failover"
                HStack(spacing: 8) {
                    Image(systemName: isAlert ? "exclamationmark.triangle" : "arrow.right")
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundColor(isAlert ? t.danger : t.inkSecondary)
                    Text(sug.label)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(t.ink)
                        .lineLimit(1)
                    Spacer()
                    if let pid = sug.providerId, pid != vm.activeProvider?.id {
                        Button(action: {
                            vm.onSelectProvider?(pid)
                            vm.promptFeedback = "Bascule vers \(vm.shortName(sug.providerName ?? pid))."
                        }) {
                            Text("Basculer")
                                .font(.system(size: 10.5, weight: .semibold))
                                .padding(.horizontal, 7.5)
                                .padding(.vertical, 2.5)
                                .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))
                                .foregroundColor(isAlert ? t.danger : t.ink)
                        }
                        .buttonStyle(PressScaleStyle())
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(t.divider, lineWidth: 0.6))
                .help(sug.reason)
            }

            // Clean read-only preview
            if showPreview && !res.rewritten.isEmpty {
                ScrollView {
                    Text(res.rewritten)
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundColor(t.ink.opacity(0.90))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                        .padding(10)
                }
                .frame(maxHeight: 112)
                .background(t.surface)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            }

            Spacer(minLength: 0)

            if !vm.promptFeedback.isEmpty {
                Text(vm.promptFeedback)
                    .font(.system(size: 11))
                    .foregroundColor(t.inkSecondary)
                    .lineLimit(1)
            }

            // Action bar: Compiler & Copier + Envoyer + Compacter + Handoff
            HStack(spacing: 6) {
                Button(action: {
                    let out = vm.analysis
                    guard !out.rewritten.isEmpty else { return }
                    vm.recordSessionAction(before: out.tokensBefore, after: out.tokensAfter, intent: out.intent)
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(out.rewritten, forType: .string)
                    let savedTxt = out.savedTokens > 0 ? "-\(out.savedTokens) tok" : "+\(out.constraintsAdded) contraintes"
                    vm.promptFeedback = "Compilé et copié (\(savedTxt))."
                }) {
                    Text("Compiler & Copier")
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(t.primaryBg)
                        .foregroundColor(t.primaryFg)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(PressScaleStyle())
                .disabled(vm.draftPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Button(action: {
                    let out = vm.analysis
                    guard !out.rewritten.isEmpty else { return }
                    vm.onSendToTargetApp?(out.rewritten, true)
                }) {
                    HStack(spacing: 4) {
                        Text("Envoyer")
                            .font(.system(size: 11.5, weight: .medium))
                        Text("⌘↩")
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundColor(t.inkTertiary)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 7)
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))
                    .foregroundColor(t.ink)
                }
                .buttonStyle(PressScaleStyle())
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(vm.isBusy || vm.draftPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Button(action: {
                    let hasDraft = !vm.draftPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    if hasDraft {
                        let c = MasterPromptEngine.compactSessionText(vm.draftPrompt)
                        guard !c.text.isEmpty else { return }
                        vm.recordSessionAction(before: c.before, after: c.after, intent: "Compact")
                        vm.draftPrompt = c.text
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(c.text, forType: .string)
                        vm.promptFeedback = "Compacté : \(c.before)→\(c.after) tok (~-\(Int(round(c.savedPct))) %)."
                    } else {
                        vm.onSendToTargetApp?("/compact", vm.canCompactHost)
                    }
                }) {
                    Text(vm.draftPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Compacter" : "Compacter")
                        .font(.system(size: 11.5, weight: .medium))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(t.divider, lineWidth: 0.6))
                        .foregroundColor(t.inkSecondary)
                }
                .buttonStyle(PressScaleStyle())
                .help("Compacte le brouillon s’il contient du texte, sinon envoie /compact à la session active")

                Button(action: { vm.prepareHandoff(for: vm.activeProvider, insertIntoPrompt: true) }) {
                    Text("Handoff")
                        .font(.system(size: 11.5, weight: .medium))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(t.divider, lineWidth: 0.6))
                        .foregroundColor(t.inkSecondary)
                }
                .buttonStyle(PressScaleStyle())
                .help("Préparer un handoff prêt à relire ou envoyer avant changement de fournisseur")

                Spacer()

                if !vm.hasAccessibility {
                    Button(action: { vm.onRequestAccessibility?() }) {
                        Text("AX")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(t.warning)
                    }
                    .buttonStyle(PressScaleStyle())
                    .help("Activer l’autorisation Accessibilité macOS")
                }
            }
        }
    }

    private func ruleToggle(_ label: String, isOn: Binding<Bool>) -> some View {
        Button(action: { isOn.wrappedValue.toggle() }) {
            Text(label)
                .font(.system(size: 10.5, weight: isOn.wrappedValue ? .semibold : .medium))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(isOn.wrappedValue ? t.chipStrong : Color.clear)
                .overlay(Capsule().strokeBorder(isOn.wrappedValue ? t.border : t.divider, lineWidth: 0.6))
                .foregroundColor(isOn.wrappedValue ? t.ink : t.inkTertiary)
                .clipShape(Capsule())
        }
        .buttonStyle(PressScaleStyle())
    }

    // MARK: Tab 1 — Quotas (Single System Row + Clean Provider List)

    private var quotasTab: some View {
        let allProviders = vm.snapshot?.providers ?? []
        let primary = allProviders.filter { $0.status == "active" || $0.is_active == true }
        let secondary = allProviders.filter { $0.status != "active" && $0.is_active != true }
        let gpu = vm.snapshot?.gpu
        let act = vm.snapshot?.activity
        let sp = vm.snapshot?.speed

        return VStack(alignment: .leading, spacing: 10) {
            // Single flat 3-column system & activity strip (GPU | Système RAM/CPU | Activité & vitesse)
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("GPU")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(t.inkTertiary)
                    if gpu?.available == true, let util = gpu?.utilization_pct {
                        Text("\(Int(round(util))) %")
                            .font(.system(size: 14, weight: .semibold).monospacedDigit())
                            .foregroundColor(util >= 85 ? t.warning : t.ink)
                        if let used = gpu?.vram_used_mb, let tot = gpu?.vram_total_mb, tot > 0 {
                            Text("\(used)/\(tot) Mo")
                                .font(.system(size: 9.5).monospacedDigit())
                                .foregroundColor(t.inkSecondary)
                                .lineLimit(1)
                        }
                    } else {
                        Text("N/D")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(t.inkTertiary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .help(gpu?.name ?? "GPU local")

                Rectangle().fill(t.divider).frame(width: 0.6, height: 34)

                VStack(alignment: .leading, spacing: 2) {
                    Text(vm.L("System", "Système"))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(t.inkTertiary)
                    if let ramPct = act?.ram_used_pct {
                        Text("RAM \(Int(round(ramPct))) %")
                            .font(.system(size: 14, weight: .semibold).monospacedDigit())
                            .foregroundColor(ramPct >= 88 ? t.warning : t.ink)
                        let cpuTxt = act?.load_1m.map { String(format: "charge %.1f", $0) } ?? ""
                        let gbTxt = (act?.ram_used_gb != nil && act?.ram_total_gb != nil)
                            ? String(format: "%.1f/%.0f Go", act!.ram_used_gb!, act!.ram_total_gb!)
                            : ""
                        Text([gbTxt, cpuTxt].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.system(size: 9.5).monospacedDigit())
                            .foregroundColor(t.inkSecondary)
                            .lineLimit(1)
                    } else if let l1 = act?.load_1m {
                        Text(String(format: "%.2f", l1))
                            .font(.system(size: 14, weight: .semibold).monospacedDigit())
                            .foregroundColor(act?.heavy_load == true ? t.warning : t.ink)
                        Text("charge 1 min")
                            .font(.system(size: 9.5))
                            .foregroundColor(t.inkSecondary)
                    } else {
                        Text("N/D")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(t.inkTertiary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 11)
                .padding(.vertical, 8)

                Rectangle().fill(t.divider).frame(width: 0.6, height: 34)

                VStack(alignment: .leading, spacing: 2) {
                    Text(vm.L("Activity", "Activité"))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(t.inkTertiary)
                    if let tps = sp?.tok_per_sec ?? vm.activeProvider?.tok_per_sec {
                        Text(String(format: "%.1f t/s", tps))
                            .font(.system(size: 14, weight: .semibold).monospacedDigit())
                            .foregroundColor(t.positive)
                        let sess = act?.active_sessions_5h ?? 0
                        Text(sess > 0 ? "\(sess) sess. (5h)" : (sp?.avg_tok_per_sec.map { String(format: "moy %.0f t/s", $0) } ?? "Actif"))
                            .font(.system(size: 9.5).monospacedDigit())
                            .foregroundColor(t.inkSecondary)
                            .lineLimit(1)
                    } else {
                        let sess = act?.active_sessions_5h ?? 0
                        let live = act?.live_providers_15m ?? 0
                        Text(sess > 0 ? "\(sess) sess. 5h" : (live > 0 ? "\(live) actif" : "N/D"))
                            .font(.system(size: 13, weight: .semibold).monospacedDigit())
                            .foregroundColor(sess > 0 || live > 0 ? t.ink : t.inkTertiary)
                        if let others = vm.otherMeasuredSpeedsLine {
                            Text(others)
                                .font(.system(size: 9.5).monospacedDigit())
                                .foregroundColor(t.inkSecondary)
                                .lineLimit(1)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
            }
            .background(t.surface)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            // Quick session controls (always reachable)
            HStack(spacing: 6) {
                Button(action: { vm.onSendToTargetApp?("/compact", vm.canCompactHost) }) {
                    Label("Compacter", systemImage: "arrow.down.right.and.arrow.up.left")
                        .font(.system(size: 11, weight: .medium))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .background(t.chip)
                        .foregroundColor(t.ink)
                        .clipShape(Capsule())
                }
                .buttonStyle(PressScaleStyle())
                .help("Envoyer /compact dans la session active")

                Button(action: { vm.prepareHandoff(for: vm.activeProvider, insertIntoPrompt: true) }) {
                    Label("Handoff", systemImage: "arrow.triangle.2.circlepath")
                        .font(.system(size: 11, weight: .medium))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .background(t.chip)
                        .foregroundColor(t.ink)
                        .clipShape(Capsule())
                }
                .buttonStyle(PressScaleStyle())
                .help("Préparer un handoff vers un autre fournisseur")

                Spacer()

                if vm.snapshot?.active_provider_mode == "manual" {
                    Button(action: { vm.onSelectProvider?("auto") }) {
                        Text("Repasser en Auto")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(t.inkSecondary)
                    }
                    .buttonStyle(PressScaleStyle())
                } else {
                    Text("Suivi Auto")
                        .font(.system(size: 10.5))
                        .foregroundColor(t.inkTertiary)
                }
            }
            .padding(.horizontal, 2)

            if !vm.hasAccessibility {
                HStack(spacing: 8) {
                    Text("Autorise Accessibilité pour ancrer la barre au-dessus du champ.")
                        .font(.system(size: 11))
                        .foregroundColor(t.inkSecondary)
                        .lineLimit(1)
                    Spacer()
                    Button(action: { vm.onRequestAccessibility?() }) {
                        Text("Activer")
                            .font(.system(size: 10.5, weight: .semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .foregroundColor(t.warning)
                            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))
                    }
                    .buttonStyle(PressScaleStyle())
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 7)
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(t.divider, lineWidth: 0.6))
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(primary) { p in
                        providerRow(p)
                    }

                    if !secondary.isEmpty {
                        Text("Autres détectés")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(t.inkTertiary)
                            .padding(.top, 6)
                            .padding(.horizontal, 2)

                        VStack(spacing: 0) {
                            ForEach(Array(secondary.enumerated()), id: \.element.id) { idx, p in
                                HStack(spacing: 9) {
                                    ProviderLogoView(providerId: p.id, isDark: isDark, size: 16)
                                    Text(vm.shortName(p.name))
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundColor(t.inkSecondary)
                                    Spacer()
                                    Button(action: { vm.onSelectProvider?(p.id) }) {
                                        Text("Sélectionner")
                                            .font(.system(size: 10.5))
                                            .foregroundColor(t.inkTertiary)
                                    }
                                    .buttonStyle(PressScaleStyle())
                                }
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                if idx < secondary.count - 1 {
                                    Rectangle().fill(t.divider).frame(height: 0.6).padding(.leading, 36)
                                }
                            }
                        }
                        .background(t.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
            }
        }
    }

    private func providerRow(_ p: SnapshotV4.ProviderInfo) -> some View {
        let isActive = p.is_active == true
        let wins = p.windows ?? []
        let thr = vm.alertThresholdPct

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 9) {
                ProviderLogoView(providerId: p.id, isDark: isDark, size: 20)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text(vm.shortName(p.name))
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(t.ink)
                        if isActive {
                            Text(vm.L("Active", "Actif"))
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundColor(p.low_remaining_alert == true ? t.danger : t.inkTertiary)
                        }
                    }
                    if let model = p.model, !model.isEmpty {
                        let ageTxt = p.last_activity_age_s.map { MasterPromptEngine.formatAge($0) }
                        Text([model, (ageTxt != nil && ageTxt != "—") ? ageTxt! : nil].compactMap { $0 }.joined(separator: " · "))
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(t.inkTertiary)
                            .lineLimit(1)
                    }
                }
                Spacer()
                if let tps = p.tok_per_sec {
                    Text(String(format: "%.0f t/s", tps))
                        .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                        .foregroundColor(t.inkSecondary)
                }
                if !isActive {
                    Button(action: { vm.onSelectProvider?(p.id) }) {
                        Text(vm.L("Use", "Activer"))
                            .font(.system(size: 10.5, weight: .medium))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(t.divider, lineWidth: 0.6))
                            .foregroundColor(t.inkSecondary)
                    }
                    .buttonStyle(PressScaleStyle())
                }
            }

            if !wins.isEmpty {
                HStack(spacing: 12) {
                    ForEach(wins) { w in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(w.label)
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundColor(t.inkTertiary)
                                Spacer()
                                if w.is_quota == true, let rem = w.remaining_pct {
                                    Text("\(Int(round(rem))) %")
                                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                                        .foregroundColor(rem <= thr ? t.danger : (rem <= thr + 5.0 ? t.warning : t.ink))
                                } else if let sess = w.sessions {
                                    Text("\(sess) sess.")
                                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                                        .foregroundColor(t.ink)
                                } else if let detail = w.detail {
                                    Text(detail)
                                        .font(.system(size: 10))
                                        .foregroundColor(t.inkTertiary)
                                        .lineLimit(1)
                                }
                            }
                            if w.is_quota == true, let rem = w.remaining_pct {
                                SlimProgressBar(
                                    fraction: rem / 100.0,
                                    color: rem <= thr ? t.danger : (rem <= thr + 5.0 ? t.warning : t.ink.opacity(0.65)),
                                    trackColor: t.track,
                                    height: 3
                                )
                                if let reset = w.reset_in {
                                    Text(w.reset_expired == true ? vm.L("Reset · window passed", "Réinitialisé · fenêtre passée") : reset)
                                        .font(.system(size: 9.5))
                                        .foregroundColor(t.inkTertiary)
                                }
                            } else if let cost = w.cost_usd, cost > 0 {
                                Text("$\(String(format: "%.2f", cost)) · \(vm.formatK(w.tokens ?? 0)) tok")
                                    .font(.system(size: 9.5).monospacedDigit())
                                    .foregroundColor(t.inkTertiary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }

            if p.context_pct != nil || p.low_remaining_alert == true {
                HStack {
                    if let ctx = p.context_pct {
                        Text("\(vm.L("Context", "Contexte")) \(Int(round(ctx)))%")
                            .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                            .foregroundColor(ctx >= vm.compactThresholdPct ? t.warning : t.inkTertiary)
                    }
                    Spacer()
                    if p.low_remaining_alert == true {
                        Button(action: {
                            if isActive, vm.preparedHandoff != nil {
                                vm.executePreparedHandoff()
                            } else {
                                vm.prepareHandoff(for: p, insertIntoPrompt: true)
                            }
                        }) {
                            Text(isActive && vm.preparedHandoff?.switch_to_name != nil ? "Basculer + Handoff" : "Handoff")
                                .font(.system(size: 10.5, weight: .semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .foregroundColor(t.danger)
                                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))
                        }
                        .buttonStyle(PressScaleStyle())
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(isActive ? t.surfaceActive : t.surface)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    // MARK: Tab 2 — Économies (Strict Split: Mesuré RTK vs Estimé ~Prompt/Compact + 7j Sparklines)

    private func shortDayLabel(_ iso: String) -> String {
        let parts = iso.split(separator: "-")
        guard parts.count == 3 else { return "" }
        return String(parts[2])
    }

    private var savingsTab: some View {
        let s = vm.snapshot?.savings
        let rtk = s?.measured_rtk
        let est = s?.estimated_local
        let st = vm.snapshot?.storage

        let rtkSaved = rtk?.total_saved ?? s?.rtk_saved_tokens ?? 0
        let rtkGlobal = rtk?.global_pct ?? s?.rtk_global_pct ?? 0
        let rtkFiltered = rtk?.filtered_pct ?? s?.rtk_filtered_pct ?? 0
        let rtkTodaySaved = rtk?.today_saved ?? s?.rtk_today_saved ?? 0
        let rtkTodayIn = rtk?.today_input ?? 0
        let rtkTodayOut = max(0, rtkTodayIn - rtkTodaySaved)
        let rtkTodayPct = rtk?.today_pct ?? s?.rtk_today_pct ?? 0
        let rtkTodayBypass = rtk?.today_bypass_pct ?? s?.rtk_today_bypass_pct ?? 0

        let weekSaved = rtk?.week_saved ?? 0
        let weekIn = rtk?.week_input ?? 0
        let weekPct = rtk?.week_pct ?? 0
        let weekCmds = rtk?.week_commands ?? 0
        let rtkDaily = rtk?.daily_7d ?? []
        let rtkPctSeries = rtkDaily.map { $0.saved_pct ?? 0.0 }
        let rtkLabels = rtkDaily.map { shortDayLabel($0.date) }
        let peakPct = rtkPctSeries.max() ?? 0.0

        let estCount = est?.prompt_count ?? s?.master_prompt?.count ?? 0
        let estSaved = est?.prompt_saved ?? s?.master_prompt?.saved_tokens ?? 0
        let estNet = est?.prompt_net_saved ?? s?.master_prompt?.net_saved_tokens ?? estSaved
        let estTodayCount = est?.today_count ?? s?.master_prompt?.today_count ?? 0
        let estTodaySaved = est?.today_saved ?? s?.master_prompt?.today_saved ?? 0
        let estHasOverhead = estCount > 0 && estNet < 0

        let weeklyQuotaWin: SnapshotV4.QuotaWindow? = {
            let provs = vm.snapshot?.providers ?? []
            if let act = provs.first(where: { $0.is_active == true }),
               let qw = act.windows?.first(where: { $0.is_quota == true && ($0.label == "7j" || $0.label == "7d") }) {
                return qw
            }
            for p in provs {
                if let qw = p.windows?.first(where: { $0.is_quota == true && ($0.label == "7j" || $0.label == "7d") }) {
                    return qw
                }
            }
            return nil
        }()

        let savedFrac: Double = rtkTodayIn > 0 ? min(1.0, max(0.0, Double(rtkTodayOut) / Double(rtkTodayIn))) : 1.0

        return ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 8) {
                // 1. HERO CARD — Today's Savings (With vs Without RTK + Skills/Prompt today)
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text(vm.L("Today's savings · Measured (RTK)", "Économie du jour · Mesuré (RTK)"))
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(t.inkSecondary)
                        Spacer()
                        Text(rtk?.bypass_alert == true ? String(format: "bypass %.0f%%", rtkTodayBypass) : String(format: "all-time: -%.1f%% (%@)", rtkGlobal, vm.formatK(rtkSaved)))
                            .font(.system(size: 9.5).monospacedDigit())
                            .foregroundColor(rtk?.bypass_alert == true ? t.warning : t.inkTertiary)
                    }

                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(rtkTodaySaved > 0 ? "-\(vm.formatK(rtkTodaySaved)) tok" : "0 tok")
                            .font(.system(size: 20, weight: .bold).monospacedDigit())
                            .foregroundColor(t.ink)
                        if rtkTodayIn > 0 {
                            Text(String(format: "(-%.1f%% %@)", rtkTodayPct, vm.L("saved", "économisés")))
                                .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                                .foregroundColor(t.inkSecondary)
                        }
                        Spacer()
                    }

                    if rtkTodayIn > 0 {
                        // Crisp monochrome With vs Without comparison bar
                        VStack(alignment: .leading, spacing: 3) {
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                                        .fill(t.track)
                                        .frame(width: geo.size.width, height: 6)
                                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                                        .fill(t.ink.opacity(0.72))
                                        .frame(width: max(4, geo.size.width * savedFrac), height: 6)
                                }
                            }
                            .frame(height: 6)
                            HStack {
                                Text("\(vm.L("Without RTK", "Sans RTK")): \(vm.formatK(rtkTodayIn))")
                                    .font(.system(size: 9.5).monospacedDigit())
                                    .foregroundColor(t.inkTertiary)
                                Spacer()
                                Text("\(vm.L("With RTK", "Avec RTK")): \(vm.formatK(rtkTodayOut))")
                                    .font(.system(size: 9.5, weight: .medium).monospacedDigit())
                                    .foregroundColor(t.ink)
                            }
                        }
                    } else {
                        Text(vm.L("No terminal commands recorded today yet.", "Aucune commande terminal enregistrée aujourd’hui."))
                            .font(.system(size: 10))
                            .foregroundColor(t.inkTertiary)
                    }

                    Rectangle().fill(t.divider).frame(height: 0.6)

                    // Skills & Prompt impact today (With vs Without baseline, honestly marked Estimated)
                    HStack(alignment: .center, spacing: 8) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(vm.L("Skills & Prompt today (~est.)", "Skills & Prompt du jour (~est.)"))
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(t.inkSecondary)
                            let sessTxt = vm.sessionActionsCount > 0
                                ? "\(vm.L("Session", "Session")): ~\(vm.formatK(vm.sessionEstimatedSavedTokens)) (\(vm.sessionActionsCount) act.)"
                                : (estTodayCount > 0 ? "\(estTodayCount) \(vm.L("compiled today", "compilés auj."))" : vm.L("No prompt compiled today (skill impact not metered by LLM)", "Aucun prompt compilé auj. (impact skill non mesuré côté LLM)"))
                            Text(sessTxt)
                                .font(.system(size: 9.5))
                                .foregroundColor(t.inkTertiary)
                                .lineLimit(2)
                        }
                        Spacer()
                        let todayDeltaText: String = {
                            if vm.sessionActionsCount > 0 && vm.sessionEstimatedSavedTokens > 0 {
                                return "~-\(vm.formatK(vm.sessionEstimatedSavedTokens))"
                            }
                            if estTodaySaved > 0 { return "~-\(vm.formatK(estTodaySaved))" }
                            if estHasOverhead { return "+\(vm.formatK(abs(estNet))) *" }
                            return "—"
                        }()
                        Text(todayDeltaText)
                            .font(.system(size: 12.5, weight: .semibold).monospacedDigit())
                            .foregroundColor(estHasOverhead && estTodaySaved == 0 && vm.sessionEstimatedSavedTokens == 0 ? t.warning : t.ink)
                    }
                    if estHasOverhead && estTodaySaved == 0 {
                        Text(vm.L("* All-time prompts: +\(vm.formatK(abs(estNet))) contract tokens added (structured mode).", "* Historique prompts : +\(vm.formatK(abs(estNet))) tokens de contrat ajoutés (mode structuré)."))
                            .font(.system(size: 9))
                            .foregroundColor(t.inkTertiary)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(t.surface)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                // 2. WEEKLY CARD — 7-Day Savings & Consumption in % + Weekly Quota %
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(vm.L("Weekly (7d) · % saved per day", "Hebdo (7 j) · % économisé par jour"))
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(t.inkSecondary)
                        Spacer()
                        if let qw = weeklyQuotaWin, let used = qw.used_pct, let rem = qw.remaining_pct {
                            Text(String(format: "%@ %.0f%% · %.0f%% %@", vm.L("7d used", "7j utilisé"), used, rem, vm.L("left", "rest.")))
                                .font(.system(size: 9.5, weight: .medium).monospacedDigit())
                                .foregroundColor(rem <= vm.alertThresholdPct ? t.danger : t.ink)
                        }
                    }

                    HStack(alignment: .bottom, spacing: 14) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(String(format: "-%.1f%%", weekPct))
                                .font(.system(size: 18, weight: .bold).monospacedDigit())
                                .foregroundColor(t.ink)
                            Text("\(vm.formatK(weekSaved)) / \(vm.formatK(weekIn))")
                                .font(.system(size: 9.5).monospacedDigit())
                                .foregroundColor(t.inkSecondary)
                            Text("\(weekCmds) cmds · \(vm.L("peak", "pic")) -\(String(format: "%.1f%%", peakPct))")
                                .font(.system(size: 9.5).monospacedDigit())
                                .foregroundColor(t.inkTertiary)
                        }
                        .frame(width: 158, alignment: .leading)

                        if !rtkPctSeries.isEmpty {
                            MiniBarSparkline(
                                values: rtkPctSeries,
                                labels: rtkLabels,
                                barColor: t.ink.opacity(0.68),
                                trackColor: t.track,
                                height: 28,
                                sqrtScale: false
                            )
                            .help(vm.L("Daily % saved by RTK over the last 7 days", "% économisé chaque jour par RTK sur les 7 derniers jours"))
                        }
                    }
                    Text(String(format: "%@: -%.1f%% · %@: -%.1f%%", vm.L("Filtered cmds", "Cmds filtrées"), rtkFiltered, vm.L("Global", "Global"), rtkGlobal))
                        .font(.system(size: 9.5).monospacedDigit())
                        .foregroundColor(t.inkTertiary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(t.surface)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                // 3. Unified 4-row client matrix (monochrome checks)
                if let clients = vm.snapshot?.clients, !clients.isEmpty {
                    VStack(spacing: 0) {
                        HStack(spacing: 0) {
                            Text(vm.L("Clients", "Clients"))
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(t.inkTertiary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            ForEach(["RTK", "CM", "Gr", "Rx"], id: \.self) { col in
                                Text(col)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(t.inkTertiary)
                                    .frame(width: 42)
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4.5)

                        Rectangle().fill(t.divider).frame(height: 0.6)

                        ForEach(Array(clients.enumerated()), id: \.element.id) { idx, c in
                            HStack(spacing: 0) {
                                Text(c.name.replacingOccurrences(of: " Code", with: "").replacingOccurrences(of: " / Gemini", with: ""))
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundColor(t.ink)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                checkCell(c.rtk)
                                checkCell(c.code_mode)
                                checkCell(c.graphify)
                                checkCell(c.repomix)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4.5)
                            .help(c.note)
                            if idx < clients.count - 1 {
                                Rectangle().fill(t.divider).frame(height: 0.6).padding(.leading, 12)
                            }
                        }
                    }
                    .background(t.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                // 4. Compact accelerator status list (monochrome)
                VStack(spacing: 0) {
                    let accs = vm.snapshot?.accelerators ?? []
                    ForEach(Array(accs.enumerated()), id: \.element.id) { idx, acc in
                        HStack(spacing: 9) {
                            Image(systemName: acc.installed ? "checkmark" : "minus")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundColor(acc.installed ? t.ink : t.inkTertiary.opacity(0.5))
                                .frame(width: 12)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(acc.name)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundColor(t.ink)
                                Text(acc.installed ? acc.measured : acc.benefit)
                                    .font(.system(size: 10))
                                    .foregroundColor(t.inkTertiary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            if !acc.installed {
                                Button(action: {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(acc.install_cmd, forType: .string)
                                    copiedInstallId = acc.id
                                }) {
                                    Text(copiedInstallId == acc.id ? vm.L("Copied", "Copié") : vm.L("Install", "Installer"))
                                        .font(.system(size: 10, weight: .medium))
                                        .padding(.horizontal, 7.5)
                                        .padding(.vertical, 2.5)
                                        .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(t.divider, lineWidth: 0.6))
                                        .foregroundColor(t.inkSecondary)
                                }
                                .buttonStyle(PressScaleStyle())
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4.5)
                        if idx < accs.count - 1 {
                            Rectangle().fill(t.divider).frame(height: 0.6).padding(.leading, 33)
                        }
                    }
                }
                .background(t.surface)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                HStack {
                    Text(vm.L("RTK measured · Prompt/Skills estimated (~) · \(st?.snapshots_count ?? 0) local snapshots", "RTK mesuré · Prompt/Skills estimés (~) · \(st?.snapshots_count ?? 0) relevés locaux"))
                        .font(.system(size: 10))
                        .foregroundColor(t.inkTertiary)
                    Spacer()
                }
                .padding(.top, 2)
                .padding(.bottom, 4)
            }
        }
    }

    private func checkCell(_ ok: Bool) -> some View {
        Image(systemName: ok ? "checkmark" : "minus")
            .font(.system(size: 10, weight: .semibold))
            .foregroundColor(ok ? t.ink : t.inkTertiary.opacity(0.45))
            .frame(width: 42)
    }

    // MARK: Settings View (Gear icon — 3 Minimal Blocks: Seuils & barre, Skills perso, Fournisseurs perso)

    private func loadSettingsFromSnapshot() {
        let cfg = vm.snapshot?.config
        cfgAlertPct = "\(Int(round(cfg?.alert_threshold_pct ?? 10)))"
        cfgCompactPct = "\(Int(round(cfg?.compact_threshold_pct ?? 75)))"
        cfgShowSpeed = cfg?.show_bar_speed ?? true
        cfgShowSavings = cfg?.show_bar_savings ?? true
        cfgShowHost = cfg?.show_bar_host ?? true
        cfgRepoPath = cfg?.default_repo_path ?? ""
    }

    private var settingsView: some View {
        let customSkills = (vm.snapshot?.skills ?? []).filter { $0.custom == true }
        let customProviders = (vm.snapshot?.providers ?? []).filter { $0.is_custom == true }

        return ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                // Block 1: Language, Thresholds & Bar elements
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(vm.L("Language, thresholds & bar", "Langue, seuils & barre"))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(t.inkSecondary)
                        Spacer()
                        HStack(spacing: 2) {
                            ForEach([("en", "English"), ("fr", "Français")], id: \.0) { code, label in
                                let sel = vm.lang == code
                                Button(action: {
                                    vm.lang = code
                                    UserDefaults.standard.set(code, forKey: "uc_lang")
                                    vm.onSaveConfig?(["language": code])
                                }) {
                                    Text(label)
                                        .font(.system(size: 10, weight: sel ? .semibold : .medium))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(sel ? t.chipStrong : Color.clear)
                                        .foregroundColor(sel ? t.ink : t.inkTertiary)
                                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                                }
                                .buttonStyle(PressScaleStyle())
                            }
                        }
                        .padding(2)
                        .background(t.chip)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }

                    HStack(spacing: 12) {
                        HStack(spacing: 6) {
                            Text("Handoff (%)")
                                .font(.system(size: 11))
                                .foregroundColor(t.ink)
                            TextField("10", text: $cfgAlertPct)
                                .textFieldStyle(.plain)
                                .font(.system(size: 11.5).monospacedDigit())
                                .frame(width: 40)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3.5)
                                .background(t.inputBg)
                                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))
                        }
                        HStack(spacing: 6) {
                            Text("Compacter (%)")
                                .font(.system(size: 11))
                                .foregroundColor(t.ink)
                            TextField("75", text: $cfgCompactPct)
                                .textFieldStyle(.plain)
                                .font(.system(size: 11.5).monospacedDigit())
                                .frame(width: 40)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3.5)
                                .background(t.inputBg)
                                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))
                        }
                        Spacer()
                    }

                    HStack(spacing: 14) {
                        Toggle(vm.L("Speed t/s", "Vitesse t/s"), isOn: $cfgShowSpeed).toggleStyle(.checkbox).font(.system(size: 11))
                        Toggle(vm.L("Savings", "Économies"), isOn: $cfgShowSavings).toggleStyle(.checkbox).font(.system(size: 11))
                        Toggle(vm.L("Host app", "App hôte"), isOn: $cfgShowHost).toggleStyle(.checkbox).font(.system(size: 11))
                        Spacer()
                    }

                    HStack(spacing: 8) {
                        TextField(vm.L("Local Git folder (optional)", "Dossier Git local (optionnel)"), text: $cfgRepoPath)
                            .textFieldStyle(.plain)
                            .font(.system(size: 11))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4.5)
                            .background(t.inputBg)
                            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))

                        Button(action: {
                            let alertVal = Double(cfgAlertPct.replacingOccurrences(of: ",", with: ".")) ?? 10.0
                            let compactVal = Double(cfgCompactPct.replacingOccurrences(of: ",", with: ".")) ?? 75.0
                            vm.onSaveConfig?([
                                "alert_threshold_pct": alertVal,
                                "compact_threshold_pct": compactVal,
                                "show_bar_speed": cfgShowSpeed,
                                "show_bar_savings": cfgShowSavings,
                                "show_bar_host": cfgShowHost,
                                "default_repo_path": cfgRepoPath.trimmingCharacters(in: .whitespacesAndNewlines),
                                "language": vm.lang,
                            ])
                        }) {
                            Text(vm.L("Save", "Enregistrer"))
                                .font(.system(size: 11, weight: .semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4.5)
                                .background(t.primaryBg)
                                .foregroundColor(t.primaryFg)
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }
                        .buttonStyle(PressScaleStyle())
                    }
                }
                .padding(11)
                .background(t.surface)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                // Block 2: Custom Skills CRUD (local Markdown, 0600, no secrets)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Skills perso (\(customSkills.count))")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(t.inkSecondary)
                        Spacer()
                        Button(action: {
                            skName = ""; skDesc = ""; skBody = ""
                            showSkillForm.toggle()
                        }) {
                            Text(showSkillForm ? "Fermer" : "+ Nouveau skill")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundColor(t.ink)
                        }
                        .buttonStyle(PressScaleStyle())
                    }

                    if showSkillForm {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                TextField("identifiant (ex. revue-tva)", text: $skName)
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 11))
                                    .padding(.horizontal, 7).padding(.vertical, 4)
                                    .background(t.inputBg)
                                    .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))
                                TextField("description courte", text: $skDesc)
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 11))
                                    .padding(.horizontal, 7).padding(.vertical, 4)
                                    .background(t.inputBg)
                                    .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))
                            }
                            TextEditor(text: $skBody)
                                .font(.system(size: 11))
                                .scrollContentBackground(.hidden)
                                .frame(height: 58)
                                .padding(4)
                                .background(t.inputBg)
                                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))
                            HStack {
                                Spacer()
                                Button(action: {
                                    vm.onSaveSkill?(["name": skName, "description": skDesc, "body": skBody])
                                    showSkillForm = false
                                }) {
                                    Text("Sauvegarder")
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .padding(.horizontal, 9).padding(.vertical, 4)
                                        .background(t.primaryBg).foregroundColor(t.primaryFg)
                                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                }
                                .buttonStyle(PressScaleStyle())
                            }
                        }
                    }

                    if customSkills.isEmpty && !showSkillForm {
                        Text("Aucun skill personnalisé. Crée un modèle Markdown local réutilisable.")
                            .font(.system(size: 10.5))
                            .foregroundColor(t.inkTertiary)
                    } else {
                        ForEach(customSkills) { sk in
                            HStack {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(sk.name).font(.system(size: 11, weight: .medium)).foregroundColor(t.ink)
                                    Text(sk.description ?? "").font(.system(size: 10)).foregroundColor(t.inkTertiary).lineLimit(1)
                                }
                                Spacer()
                                Button("Modifier") {
                                    skName = sk.name; skDesc = sk.description ?? ""; skBody = sk.body ?? ""
                                    showSkillForm = true
                                }
                                .font(.system(size: 10)).buttonStyle(PressScaleStyle()).foregroundColor(t.inkSecondary)
                                Button("Suppr.") { vm.onDeleteSkill?(sk.name) }
                                    .font(.system(size: 10)).buttonStyle(PressScaleStyle()).foregroundColor(t.danger)
                            }
                        }
                    }
                }
                .padding(11)
                .background(t.surface)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                // Block 3: Custom Providers CRUD (declarative JSON only, zero shell exec, zero secrets)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Fournisseurs perso (\(customProviders.count))")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(t.inkSecondary)
                        Spacer()
                        Button(action: {
                            pvId = ""; pvName = ""; pvModel = ""; pvWindow = "5h"; pvRemaining = ""; pvReset = ""
                            showProviderForm.toggle()
                        }) {
                            Text(showProviderForm ? "Fermer" : "+ Ajouter")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundColor(t.ink)
                        }
                        .buttonStyle(PressScaleStyle())
                    }

                    if showProviderForm {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                TextField("id (ex. deepseek)", text: $pvId)
                                    .textFieldStyle(.plain).font(.system(size: 11))
                                    .padding(.horizontal, 7).padding(.vertical, 4)
                                    .background(t.inputBg).overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))
                                TextField("Nom affiché", text: $pvName)
                                    .textFieldStyle(.plain).font(.system(size: 11))
                                    .padding(.horizontal, 7).padding(.vertical, 4)
                                    .background(t.inputBg).overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))
                            }
                            HStack(spacing: 6) {
                                TextField("Modèle", text: $pvModel)
                                    .textFieldStyle(.plain).font(.system(size: 11))
                                    .padding(.horizontal, 7).padding(.vertical, 4)
                                    .background(t.inputBg).overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))
                                TextField("Fenêtre (5h)", text: $pvWindow)
                                    .textFieldStyle(.plain).font(.system(size: 11)).frame(width: 72)
                                    .padding(.horizontal, 7).padding(.vertical, 4)
                                    .background(t.inputBg).overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))
                                TextField("% rest.", text: $pvRemaining)
                                    .textFieldStyle(.plain).font(.system(size: 11).monospacedDigit()).frame(width: 60)
                                    .padding(.horizontal, 7).padding(.vertical, 4)
                                    .background(t.inputBg).overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))
                            }
                            HStack {
                                Text("Déclaratif uniquement · zéro clé API · zéro script.")
                                    .font(.system(size: 9.5)).foregroundColor(t.inkTertiary)
                                Spacer()
                                Button(action: {
                                    var payload: [String: Any] = [
                                        "id": pvId.isEmpty ? pvName : pvId,
                                        "name": pvName,
                                        "model": pvModel,
                                        "window_label": pvWindow.isEmpty ? "5h" : pvWindow,
                                        "reset_in": pvReset,
                                    ]
                                    if let rem = Double(pvRemaining.replacingOccurrences(of: ",", with: ".")) {
                                        payload["remaining_pct"] = rem
                                    }
                                    vm.onSaveProvider?(payload)
                                    showProviderForm = false
                                }) {
                                    Text("Enregistrer")
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .padding(.horizontal, 9).padding(.vertical, 4)
                                        .background(t.primaryBg).foregroundColor(t.primaryFg)
                                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                }
                                .buttonStyle(PressScaleStyle())
                            }
                        }
                    }

                    if customProviders.isEmpty && !showProviderForm {
                        Text("Aucun fournisseur perso. Stocké en JSON 0600 dans providers.d.")
                            .font(.system(size: 10.5))
                            .foregroundColor(t.inkTertiary)
                    } else {
                        ForEach(customProviders) { cp in
                            HStack {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(cp.name).font(.system(size: 11, weight: .medium)).foregroundColor(t.ink)
                                    let remTxt = cp.min_remaining_pct.map { "\(Int(round($0))) % restant" } ?? "manuel"
                                    Text("\(cp.model ?? "—") · \(remTxt)").font(.system(size: 10)).foregroundColor(t.inkTertiary)
                                }
                                Spacer()
                                Button("Modifier") {
                                    pvId = cp.id; pvName = cp.name; pvModel = cp.model ?? ""
                                    pvWindow = cp.windows?.first?.label ?? "5h"
                                    pvRemaining = cp.min_remaining_pct.map { "\(Int(round($0)))" } ?? ""
                                    pvReset = cp.windows?.first?.reset_in ?? ""
                                    showProviderForm = true
                                }
                                .font(.system(size: 10)).buttonStyle(PressScaleStyle()).foregroundColor(t.inkSecondary)
                                Button("Suppr.") { vm.onDeleteProvider?(cp.id) }
                                    .font(.system(size: 10)).buttonStyle(PressScaleStyle()).foregroundColor(t.danger)
                            }
                        }
                    }
                }
                .padding(11)
                .background(t.surface)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                if !vm.settingsFeedback.isEmpty {
                    Text(vm.settingsFeedback)
                        .font(.system(size: 11))
                        .foregroundColor(t.inkSecondary)
                }
            }
        }
    }

    // MARK: Tab 3 — Modern Skills Manager (Search, Filters, Local & Git Import)

    private func pickLocalSkill() {
        let panel = NSOpenPanel()
        panel.title = vm.L("Import a local skill (.md or folder with SKILL.md)", "Importer un skill local (.md ou dossier avec SKILL.md)")
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.resolvesAliases = false
        if panel.runModal() == .OK, let url = panel.url {
            vm.skillImportFeedback = vm.L("Importing…", "Import en cours…")
            vm.onImportSkillLocal?(url.path)
        }
    }

    private var skillsTab: some View {
        let allSkills = vm.snapshot?.skills ?? []
        let query = vm.skillSearch.trimmingCharacters(in: .whitespaces).lowercased()
        let activeCount = allSkills.filter { $0.enabled }.count
        let filtered = allSkills.filter { sk in
            let matchSearch = query.isEmpty || sk.name.lowercased().contains(query) || (sk.description ?? "").lowercased().contains(query)
            if !matchSearch { return false }
            switch vm.skillFilter {
            case "active": return sk.enabled
            case "builtin": return sk.builtin == true
            case "custom": return sk.custom == true
            case "local": return sk.builtin != true && sk.custom != true
            default: return true
            }
        }
        let builtins = filtered.filter { $0.builtin == true }
        let customs = filtered.filter { $0.custom == true }
        let locals = filtered.filter { $0.builtin != true && $0.custom != true }

        return VStack(alignment: .leading, spacing: 8) {
            // Top bar: Search + Import Local + Import Git
            HStack(spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                        .foregroundColor(t.inkTertiary)
                    TextField(vm.L("Search skills…", "Rechercher…"), text: $vm.skillSearch)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5))
                        .foregroundColor(t.ink)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(t.inputBg)
                .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))

                Button(action: pickLocalSkill) {
                    HStack(spacing: 3.5) {
                        Image(systemName: "folder")
                            .font(.system(size: 10))
                        Text(vm.L("Local", "Local"))
                            .font(.system(size: 10.5, weight: .medium))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))
                    .foregroundColor(t.ink)
                }
                .buttonStyle(PressScaleStyle())
                .help(vm.L("Import a local SKILL.md or skill folder (0600, no secrets)", "Importer un SKILL.md ou dossier local (0600, zéro secret)"))

                Button(action: {
                    withAnimation(.easeOut(duration: 0.14)) { showGitImportBar.toggle() }
                }) {
                    HStack(spacing: 3.5) {
                        Image(systemName: "link")
                            .font(.system(size: 10))
                        Text("Git")
                            .font(.system(size: 10.5, weight: .medium))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(showGitImportBar ? t.chipStrong : Color.clear)
                    .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))
                    .foregroundColor(t.ink)
                }
                .buttonStyle(PressScaleStyle())
                .help(vm.L("Import SKILL.md from an HTTPS GitHub/GitLab URL (no scripts run)", "Importer SKILL.md depuis une URL HTTPS GitHub/GitLab (zéro script exécuté)"))
            }

            if showGitImportBar {
                HStack(spacing: 6) {
                    TextField("https://github.com/owner/repo", text: $gitSkillUrl)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4.5)
                        .background(t.inputBg)
                        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(t.border, lineWidth: 0.6))
                    Button(action: {
                        let url = gitSkillUrl.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !url.isEmpty else { return }
                        vm.skillImportFeedback = vm.L("Cloning & validating…", "Import et vérification…")
                        vm.onImportSkillGit?(url)
                        gitSkillUrl = ""
                    }) {
                        Text(vm.L("Import", "Importer"))
                            .font(.system(size: 10.5, weight: .semibold))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4.5)
                            .background(t.primaryBg)
                            .foregroundColor(t.primaryFg)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(PressScaleStyle())
                }
            }

            // Filter row + active counter
            HStack(spacing: 4) {
                let filters: [(String, String)] = [
                    ("all", vm.L("All", "Tous")),
                    ("active", vm.L("Active", "Actifs")),
                    ("builtin", vm.L("Built-in", "Intégrés")),
                    ("custom", vm.L("Custom", "Perso")),
                    ("local", vm.L("Local", "Locaux")),
                ]
                ForEach(filters, id: \.0) { key, lbl in
                    let sel = vm.skillFilter == key
                    Button(action: { vm.skillFilter = key }) {
                        Text(lbl)
                            .font(.system(size: 10, weight: sel ? .semibold : .medium))
                            .padding(.horizontal, 7.5)
                            .padding(.vertical, 3)
                            .background(sel ? t.chipStrong : Color.clear)
                            .foregroundColor(sel ? t.ink : t.inkTertiary)
                            .clipShape(RoundedRectangle(cornerRadius: 5.5, style: .continuous))
                    }
                    .buttonStyle(PressScaleStyle())
                }
                Spacer()
                Text("\(activeCount)/\(allSkills.count)")
                    .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                    .foregroundColor(t.inkTertiary)
            }

            if !vm.skillImportFeedback.isEmpty {
                Text(vm.skillImportFeedback)
                    .font(.system(size: 10.5))
                    .foregroundColor(t.inkSecondary)
                    .lineLimit(2)
            }

            if allSkills.isEmpty {
                VStack(spacing: 6) {
                    ProgressView().controlSize(.small)
                    Text(vm.L("Loading skills…", "Chargement des skills…"))
                        .font(.system(size: 11))
                        .foregroundColor(t.inkTertiary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if filtered.isEmpty {
                Text(vm.L("No skills match this filter.", "Aucun skill pour ce filtre."))
                    .font(.system(size: 12))
                    .foregroundColor(t.inkTertiary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.vertical, showsIndicators: true) {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        if !customs.isEmpty {
                            Text("\(vm.L("Custom & imported", "Perso & importés")) (\(customs.count))")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(t.inkTertiary)
                                .padding(.horizontal, 2)
                            VStack(spacing: 0) {
                                ForEach(Array(customs.enumerated()), id: \.element.id) { idx, sk in
                                    HStack(spacing: 8) {
                                        VStack(alignment: .leading, spacing: 1.5) {
                                            Text(sk.name)
                                                .font(.system(size: 11.5, weight: .semibold))
                                                .foregroundColor(t.ink)
                                            if let desc = sk.description, !desc.isEmpty {
                                                Text(desc)
                                                    .font(.system(size: 10))
                                                    .foregroundColor(t.inkSecondary)
                                                    .lineLimit(1)
                                            }
                                        }
                                        Spacer()
                                        Button(action: {
                                            if let body = sk.body {
                                                vm.draftPrompt = body
                                                vm.attachedSkillName = sk.name
                                                vm.selectedTab = 0
                                                vm.promptFeedback = vm.L("Skill \(sk.name) inserted.", "Skill \(sk.name) inséré.")
                                            }
                                        }) {
                                            Text(vm.L("Use", "Utiliser"))
                                                .font(.system(size: 10, weight: .medium))
                                                .padding(.horizontal, 7.5)
                                                .padding(.vertical, 3)
                                                .overlay(RoundedRectangle(cornerRadius: 5.5, style: .continuous).strokeBorder(t.divider, lineWidth: 0.6))
                                                .foregroundColor(t.ink)
                                        }
                                        .buttonStyle(PressScaleStyle())
                                        Button(action: { vm.onDeleteSkill?(sk.name) }) {
                                            Image(systemName: "trash")
                                                .font(.system(size: 10))
                                                .foregroundColor(t.inkTertiary)
                                        }
                                        .buttonStyle(PressScaleStyle())
                                        .help(vm.L("Delete skill", "Supprimer le skill"))
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6.5)
                                    if idx < customs.count - 1 {
                                        Rectangle().fill(t.divider).frame(height: 0.6).padding(.leading, 12)
                                    }
                                }
                            }
                            .background(t.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }

                        if !builtins.isEmpty {
                            Text(vm.L("Built-in", "Intégrés"))
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(t.inkTertiary)
                                .padding(.horizontal, 2)

                            VStack(spacing: 0) {
                                ForEach(Array(builtins.enumerated()), id: \.element.id) { idx, sk in
                                    HStack(spacing: 8) {
                                        VStack(alignment: .leading, spacing: 1.5) {
                                            Text(sk.name)
                                                .font(.system(size: 11.5, weight: .semibold))
                                                .foregroundColor(t.ink)
                                            if let desc = sk.description, !desc.isEmpty {
                                                Text(desc)
                                                    .font(.system(size: 10))
                                                    .foregroundColor(t.inkSecondary)
                                                    .lineLimit(1)
                                            }
                                        }
                                        Spacer()
                                        Button(action: {
                                            if let body = sk.body {
                                                vm.draftPrompt = body
                                                vm.attachedSkillName = sk.name
                                                vm.selectedTab = 0
                                                vm.promptFeedback = vm.L("Skill \(sk.name) inserted.", "Skill \(sk.name) inséré.")
                                            }
                                        }) {
                                            Text(vm.L("Use", "Utiliser"))
                                                .font(.system(size: 10, weight: .medium))
                                                .padding(.horizontal, 7.5)
                                                .padding(.vertical, 3)
                                                .overlay(RoundedRectangle(cornerRadius: 5.5, style: .continuous).strokeBorder(t.divider, lineWidth: 0.6))
                                                .foregroundColor(t.ink)
                                        }
                                        .buttonStyle(PressScaleStyle())
                                        Button(action: {
                                            if let body = sk.body {
                                                NSPasteboard.general.clearContents()
                                                NSPasteboard.general.setString(body, forType: .string)
                                                vm.promptFeedback = vm.L("Skill \(sk.name) copied.", "Skill \(sk.name) copié.")
                                            }
                                        }) {
                                            Text(vm.L("Copy", "Copier"))
                                                .font(.system(size: 10))
                                                .foregroundColor(t.inkTertiary)
                                        }
                                        .buttonStyle(PressScaleStyle())
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6.5)
                                    if idx < builtins.count - 1 {
                                        Rectangle().fill(t.divider).frame(height: 0.6).padding(.leading, 12)
                                    }
                                }
                            }
                            .background(t.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }

                        if !locals.isEmpty {
                            Text("\(vm.L("Local", "Locaux")) (\(locals.count))")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(t.inkTertiary)
                                .padding(.top, 2)
                                .padding(.horizontal, 2)

                            VStack(spacing: 0) {
                                ForEach(Array(locals.enumerated()), id: \.element.id) { idx, sk in
                                    HStack(spacing: 8) {
                                        VStack(alignment: .leading, spacing: 1) {
                                            HStack(spacing: 5) {
                                                Text(sk.name)
                                                    .font(.system(size: 11.5, weight: .medium))
                                                    .foregroundColor(sk.enabled ? t.ink : t.inkTertiary)
                                                if let src = sk.source {
                                                    Text(src)
                                                        .font(.system(size: 9.5))
                                                        .foregroundColor(t.inkTertiary)
                                                }
                                            }
                                            if let desc = sk.description, !desc.isEmpty {
                                                Text(desc)
                                                    .font(.system(size: 10))
                                                    .foregroundColor(t.inkSecondary)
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
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    if idx < locals.count - 1 {
                                        Rectangle().fill(t.divider).frame(height: 0.6).padding(.leading, 12)
                                    }
                                }
                            }
                            .background(t.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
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

// MARK: - AppDelegate (Lightweight Polling, Zero Redraw Storms, Self-Contained)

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
    private var alertedLowKeys = Set<String>()
    private var enhancedPIDs = Set<pid_t>()
    private var lastInputRelativeAnchor: [String: (dxCenter: CGFloat, topFromWinBottom: CGFloat)] = [:]
    private var lastScan = Date.distantPast
    private var lastAnchorPID: pid_t?
    private var lastComposer: AXUIElement?
    private var positionTimer: Timer?
    private var metricsTimer: Timer?
    private var isRefreshingInFlight = false

    private let bubbleWidth: CGFloat = 484
    private let bubbleHeight: CGFloat = 38
    private let drawerWidth: CGFloat = 560
    private let drawerHeight: CGFloat = 548
    private let launchAgentLabel = "dev.sheikhtechnologies.usage-control"
    private var launchAgentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(launchAgentLabel).plist")
    }
    private var isAutostartEnabled: Bool {
        FileManager.default.fileExists(atPath: launchAgentURL.path)
    }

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
        refreshMetrics(forceSlowCache: false, includeSkills: true)
        updatePosition()

        positionTimer = Timer.scheduledTimer(withTimeInterval: 0.50, repeats: true) { [weak self] _ in
            self?.updatePosition()
        }
        scheduleMetricsTimer()
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(activeAppChanged),
            name: NSWorkspace.didActivateApplicationNotification, object: nil
        )
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(activeSpaceChanged),
            name: NSWorkspace.activeSpaceDidChangeNotification, object: nil
        )
    }

    private func scheduleMetricsTimer() {
        metricsTimer?.invalidate()
        let interval: TimeInterval = vm.drawerOpen ? 10.0 : 30.0
        metricsTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            let wantSkills = self.vm.drawerOpen && self.vm.selectedTab == 3 && self.vm.snapshot?.skills == nil
            self.refreshMetrics(forceSlowCache: false, includeSkills: wantSkills)
        }
    }

    private func wireViewModel() {
        vm.onToggleDrawer = { [weak self] in self?.toggleDrawer() }
        vm.onSelectTargetApp = { [weak self] name in self?.setTargetApp(name) }
        vm.onSelectProvider = { [weak self] pid in self?.setActiveProvider(pid) }
        vm.onTogglePin = { [weak self] in self?.togglePin() }
        vm.onSetAppearance = { [weak self] mode in self?.setAppearance(mode) }
        vm.onNudge = { [weak self] dy in self?.nudgeY(dy) }
        vm.onResetPosition = { [weak self] in self?.resetOffset() }
        vm.onRefresh = { [weak self] force, skills in self?.refreshMetrics(forceSlowCache: force, includeSkills: skills) }
        vm.onToggleSkill = { [weak self] name in self?.toggleSkill(name) }
        vm.onSendToTargetApp = { [weak self] text, autoEnter in self?.sendToTargetApp(text: text, autoEnter: autoEnter) }
        vm.onRecordPromptStat = { [weak self] b, a, intent in self?.recordPromptStat(before: b, after: a, intent: intent) }
        vm.onRequestAccessibility = { [weak self] in self?.requestAccessibility() }
        vm.onShowProviderMenu = { [weak self] in self?.showProviderMenuFromDrawer() }
        vm.onSaveConfig = { [weak self] dict in self?.runSettingsMutation(flag: "--set-config", jsonObj: dict, okMsg: self?.vm.L("Settings saved.", "Réglages enregistrés.") ?? "Saved.") }
        vm.onSaveProvider = { [weak self] dict in self?.runSettingsMutation(flag: "--save-provider", jsonObj: dict, okMsg: self?.vm.L("Custom provider saved.", "Fournisseur perso enregistré.") ?? "Saved.") }
        vm.onDeleteProvider = { [weak self] pid in self?.runSettingsDelete(flag: "--delete-provider", value: pid, okMsg: self?.vm.L("Custom provider deleted.", "Fournisseur perso supprimé.") ?? "Deleted.") }
        vm.onSaveSkill = { [weak self] dict in self?.runSettingsMutation(flag: "--save-skill", jsonObj: dict, okMsg: self?.vm.L("Custom skill saved.", "Skill perso enregistré.") ?? "Saved.") }
        vm.onDeleteSkill = { [weak self] name in self?.runSettingsDelete(flag: "--delete-skill", value: name, okMsg: self?.vm.L("Custom skill deleted.", "Skill perso supprimé.") ?? "Deleted.") }
        vm.onImportSkillLocal = { [weak self] path in self?.runSkillImport(flag: "--import-skill-local", value: path) }
        vm.onImportSkillGit = { [weak self] url in self?.runSkillImport(flag: "--import-skill-git", value: url) }
    }

    private func runSkillImport(flag: String, value: String) {
        let script = resolvedScriptPath
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
            proc.arguments = [script, flag, value]
            let outPipe = Pipe()
            let errPipe = Pipe()
            proc.standardOutput = outPipe
            proc.standardError = errPipe
            try? proc.run()
            proc.waitUntilExit()
            let outText = String(data: outPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let errText = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            DispatchQueue.main.async {
                guard let self else { return }
                if proc.terminationStatus == 0 {
                    var summary = self.vm.L("Skill imported.", "Skill importé.")
                    if let d = outText.data(using: .utf8),
                       let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                       let list = obj["imported"] as? [String], !list.isEmpty {
                        summary = self.vm.L("Imported: ", "Importé : ") + list.joined(separator: ", ")
                    }
                    self.vm.skillImportFeedback = summary
                    self.refreshMetrics(forceSlowCache: false, includeSkills: true)
                } else {
                    self.vm.skillImportFeedback = self.vm.L("Import error: ", "Erreur d’import : ") + (self.extractJsonError(errText) ?? "failed")
                }
            }
        }
    }

    @objc private func activeAppChanged() { updatePosition() }
    @objc private func activeSpaceChanged() {
        lastScan = .distantPast
        updatePosition()
    }

    private func runSettingsMutation(flag: String, jsonObj: [String: Any], okMsg: String) {
        guard let data = try? JSONSerialization.data(withJSONObject: jsonObj),
              let jsonStr = String(data: data, encoding: .utf8) else {
            vm.settingsFeedback = "Erreur : données invalides."
            return
        }
        let script = resolvedScriptPath
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
            proc.arguments = [script, flag, jsonStr]
            let errPipe = Pipe()
            proc.standardError = errPipe
            proc.standardOutput = Pipe()
            try? proc.run()
            proc.waitUntilExit()
            let errText = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            DispatchQueue.main.async {
                guard let self else { return }
                if proc.terminationStatus == 0 {
                    self.vm.settingsFeedback = okMsg
                    self.refreshMetrics(forceSlowCache: false, includeSkills: true)
                } else {
                    self.vm.settingsFeedback = self.extractJsonError(errText) ?? "Refusé : vérifie les champs."
                }
            }
        }
    }

    private func runSettingsDelete(flag: String, value: String, okMsg: String) {
        let script = resolvedScriptPath
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
            proc.arguments = [script, flag, value]
            let errPipe = Pipe()
            proc.standardError = errPipe
            proc.standardOutput = Pipe()
            try? proc.run()
            proc.waitUntilExit()
            let errText = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            DispatchQueue.main.async {
                guard let self else { return }
                if proc.terminationStatus == 0 {
                    self.vm.settingsFeedback = okMsg
                    self.refreshMetrics(forceSlowCache: false, includeSkills: true)
                } else {
                    self.vm.settingsFeedback = self.extractJsonError(errText) ?? "Suppression refusée."
                }
            }
        }
    }

    private func extractJsonError(_ raw: String) -> String? {
        guard let data = raw.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let msg = obj["error"] as? String else {
            return raw.isEmpty ? nil : String(raw.prefix(120))
        }
        return msg
    }

    private func primaryScreenHeight() -> CGFloat {
        if let zero = NSScreen.screens.first(where: { $0.frame.origin == .zero }) {
            return zero.frame.height
        }
        return NSScreen.screens.first?.frame.height ?? NSScreen.main?.frame.height ?? 900
    }

    private func screenBestMatching(_ rect: NSRect) -> NSScreen {
        var best: NSScreen?
        var bestArea: CGFloat = 0
        for s in NSScreen.screens {
            let inter = s.frame.intersection(rect)
            if !inter.isNull {
                let area = inter.width * inter.height
                if area > bestArea {
                    bestArea = area
                    best = s
                }
            }
        }
        if let best { return best }
        let mouse = NSEvent.mouseLocation
        if let byMouse = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) {
            return byMouse
        }
        return NSScreen.main ?? NSScreen.screens.first!
    }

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
            contentRect: NSRect(x: 300, y: 226, width: drawerWidth, height: drawerHeight),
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

        let compactItem = NSMenuItem(title: "Compacter la session (/compact)", action: #selector(menuCompactSession), keyEquivalent: "")
        compactItem.target = self
        menu.addItem(compactItem)

        let handoffItem = NSMenuItem(title: "Préparer un Handoff", action: #selector(menuPrepareHandoff), keyEquivalent: "")
        handoffItem.target = self
        menu.addItem(handoffItem)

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
        let themeSub = NSMenuItem(title: "Apparence (\(vm.appearanceMode.label))", action: nil, keyEquivalent: "")
        themeSub.submenu = themeMenu
        menu.addItem(themeSub)

        menu.addItem(.separator())
        let up = NSMenuItem(title: "Monter (+12 px)", action: #selector(menuNudgeUp), keyEquivalent: "")
        up.target = self
        menu.addItem(up)
        let dn = NSMenuItem(title: "Descendre (-12 px)", action: #selector(menuNudgeDown), keyEquivalent: "")
        dn.target = self
        menu.addItem(dn)
        let rst = NSMenuItem(title: "Regreffer au-dessus du champ", action: #selector(menuResetOffset), keyEquivalent: "")
        rst.target = self
        menu.addItem(rst)

        menu.addItem(.separator())
        let autoStartItem = NSMenuItem(title: "Démarrer avec le Mac", action: #selector(menuToggleAutostart), keyEquivalent: "")
        autoStartItem.state = isAutostartEnabled ? .on : .off
        autoStartItem.target = self
        menu.addItem(autoStartItem)

        let axItem = NSMenuItem(
            title: AXIsProcessTrusted() ? "Greffage auto : Actif" : "Activer Accessibilité…",
            action: #selector(menuRequestAX), keyEquivalent: ""
        )
        axItem.target = self
        menu.addItem(axItem)

        let refItem = NSMenuItem(title: "Actualiser", action: #selector(menuRefresh), keyEquivalent: "r")
        refItem.target = self
        menu.addItem(refItem)

        menu.addItem(.separator())
        let quitItem = NSMenuItem(title: "Quitter", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    private func buildProviderMenu() -> NSMenu {
        let menu = NSMenu()
        let autoItem = NSMenuItem(title: "Automatique (dernier actif)", action: #selector(pickProvider(_:)), keyEquivalent: "")
        autoItem.representedObject = "auto"
        autoItem.state = (vm.snapshot?.pinned_provider ?? "auto") == "auto" ? .on : .off
        autoItem.target = self
        menu.addItem(autoItem)
        menu.addItem(.separator())

        let all = vm.snapshot?.providers ?? []
        let primaries = all.filter { $0.status == "active" || $0.is_active == true }
        let others = all.filter { $0.status != "active" && $0.is_active != true }

        func addProviderItem(_ p: SnapshotV4.ProviderInfo) {
            var meta: [String] = []
            if let q = p.windows?.first(where: { $0.is_quota == true }), let rem = q.remaining_pct {
                meta.append("\(Int(round(rem)))%")
            }
            if let tps = p.tok_per_sec, tps > 0 {
                meta.append("\(Int(round(tps))) t/s")
            }
            if let age = p.last_activity_age_s {
                let txt = MasterPromptEngine.formatAge(age)
                if txt != "—" { meta.append(txt) }
            }
            let suffix = meta.isEmpty ? "" : " · " + meta.joined(separator: " · ")
            let mi = NSMenuItem(title: vm.shortName(p.name) + suffix, action: #selector(pickProvider(_:)), keyEquivalent: "")
            mi.representedObject = p.id
            mi.state = (p.is_active == true) ? .on : .off
            mi.target = self
            menu.addItem(mi)
        }

        for p in primaries { addProviderItem(p) }
        if !others.isEmpty {
            menu.addItem(.separator())
            for p in others { addProviderItem(p) }
        }

        menu.addItem(.separator())
        let compactMi = NSMenuItem(title: "Compacter la session (/compact)", action: #selector(menuCompactSession), keyEquivalent: "")
        compactMi.target = self
        menu.addItem(compactMi)

        let handoffMi = NSMenuItem(title: "Préparer un Handoff…", action: #selector(menuPrepareHandoff), keyEquivalent: "")
        handoffMi.target = self
        menu.addItem(handoffMi)

        let openTab = NSMenuItem(title: "Voir quotas & activité…", action: #selector(openProvidersTab), keyEquivalent: "")
        openTab.target = self
        menu.addItem(openTab)
        return menu
    }

    private func showProviderMenu() {
        let menu = buildProviderMenu()
        menu.popUp(positioning: nil, at: NSPoint(x: 10, y: bubbleHeight + 4), in: bubblePanel.contentView)
    }

    private func showProviderMenuFromDrawer() {
        let menu = buildProviderMenu()
        menu.popUp(positioning: nil, at: NSPoint(x: 120, y: drawerHeight - 38), in: drawerPanel.contentView)
    }

    @objc private func menuCompactSession() {
        vm.onSendToTargetApp?("/compact", vm.canCompactHost)
    }

    @objc private func menuPrepareHandoff() {
        vm.prepareHandoff(for: vm.activeProvider, insertIntoPrompt: true)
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
        let hdr = NSMenuItem(title: "App d’ancrage", action: nil, keyEquivalent: "")
        hdr.isEnabled = false
        menu.addItem(hdr)
        menu.addItem(.separator())

        for name in ["Auto (IA)", "OpenBot", "Codex", "T3 Code", "Claude", "Cursor", "Antigravity", "Terminal", "Warp", "Ghostty", "App active"] {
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
        let rst = NSMenuItem(title: "Regreffer", action: #selector(menuResetOffset), keyEquivalent: "")
        rst.target = self
        menu.addItem(rst)

        menu.popUp(positioning: nil, at: NSPoint(x: bubbleWidth - 140, y: bubbleHeight + 4), in: bubblePanel.contentView)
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
        vm.promptFeedback = pid == "auto" ? "Mode Auto activé." : "Fournisseur actif : \(pid)."
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
            proc.arguments = [script, "--set-provider", pid]
            try? proc.run()
            proc.waitUntilExit()
            DispatchQueue.main.async { self?.refreshMetrics(forceSlowCache: false, includeSkills: false) }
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
            DispatchQueue.main.async { self?.refreshMetrics(forceSlowCache: false, includeSkills: false) }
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
        scheduleMetricsTimer()
        rebuildStatusMenu()
    }

    @objc private func menuToggleDrawer() { toggleDrawer() }
    @objc private func menuTogglePin() { togglePin() }
    @objc private func menuNudgeUp() { nudgeY(12) }
    @objc private func menuNudgeDown() { nudgeY(-12) }
    @objc private func menuResetOffset() { resetOffset() }
    @objc private func menuRequestAX() { requestAccessibility() }
    @objc private func menuRefresh() { refreshMetrics(forceSlowCache: true, includeSkills: true) }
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
            refreshMetrics(forceSlowCache: false, includeSkills: vm.snapshot?.skills == nil)
        } else {
            drawerPanel.orderOut(nil)
        }
        scheduleMetricsTimer()
        rebuildStatusMenu()
    }

    private func positionDrawerAboveBubble() {
        let bf = bubblePanel.frame
        let screen = screenBestMatching(bf)
        let sf = screen.visibleFrame
        var x = bf.midX - drawerWidth / 2.0
        var y = bf.maxY + 8
        if y + drawerHeight > sf.maxY - 8 { y = max(sf.minY + 8, bf.minY - drawerHeight - 8) }
        x = max(sf.minX + 8, min(x, sf.maxX - drawerWidth - 8))
        drawerPanel.setFrame(NSRect(x: x, y: y, width: drawerWidth, height: drawerHeight), display: true)
    }

    private func requestAccessibility() {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(opts)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            guard let self = self else { return }
            let trusted = AXIsProcessTrusted()
            if self.vm.hasAccessibility != trusted { self.vm.hasAccessibility = trusted }
            self.rebuildStatusMenu()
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
        let fallback = isCompact ? "/compact copié. Colle-le dans un champ vide." : "Copié. Colle le texte dans le champ."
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
                    self.vm.promptFeedback = "/compact collé dans \(target) — vérifie puis Entrée."
                    return
                }
                guard autoEnter else { return }
                if isCompact && target == "T3 Code" {
                    self.vm.promptFeedback = "/compact collé dans T3 Code — appuie sur Entrée."
                    return
                }
                guard self.focusedComposerValue(app) == text else {
                    self.vm.promptFeedback = "Vérifie le champ avant de valider. Brouillon conservé."
                    return
                }
                self.key(36)
                self.vm.promptFeedback = isCompact ? "/compact transmis à \(target)." : "Texte transmis à \(target)."
                if !isCompact && self.vm.draftPrompt == draft {
                    self.vm.recordSessionAction(before: result.tokensBefore, after: result.tokensAfter, intent: result.intent)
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

    private func asAXElement(_ obj: AnyObject) -> AXUIElement? {
        guard CFGetTypeID(obj) == AXUIElementGetTypeID() else { return nil }
        return unsafeBitCast(obj, to: AXUIElement.self)
    }

    private func focusedComposerValue(_ app: NSRunningApplication) -> String? {
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier else { return nil }
        let height = primaryScreenHeight()
        guard let window = mainWindowRect(pid: app.processIdentifier, primaryHeight: height) else { return nil }
        let element = AXUIElementCreateApplication(app.processIdentifier)
        var focused: AnyObject?
        guard AXUIElementCopyAttributeValue(element, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
              let focused, let field = asAXElement(focused) else { return nil }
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
        let trusted = AXIsProcessTrusted()
        if vm.hasAccessibility != trusted { vm.hasAccessibility = trusted }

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
            if drawerPanel.isVisible { drawerPanel.orderOut(nil); vm.drawerOpen = false; scheduleMetricsTimer() }
            return
        }

        if front.processIdentifier != myPid && !frontName.isEmpty && vm.activeHostAppName != frontName {
            vm.activeHostAppName = frontName
        }
        let effectiveTarget = (target == "Auto (IA)" || target == "App active") ? vm.activeHostAppName : target

        let primaryHeight = primaryScreenHeight()
        let ox = CGFloat(defaults.double(forKey: kOffsetXPrefix + effectiveTarget))
        let oy = CGFloat(defaults.double(forKey: kOffsetYPrefix + effectiveTarget))

        let anchorPid: pid_t = (front.processIdentifier == myPid)
            ? (NSWorkspace.shared.runningApplications.first(where: { hostName($0).localizedCaseInsensitiveContains(effectiveTarget) })?.processIdentifier ?? front.processIdentifier)
            : front.processIdentifier

        let winRect = mainWindowRect(pid: anchorPid, primaryHeight: primaryHeight)
        let screen: NSScreen = winRect.map { screenBestMatching($0) }
            ?? NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) })
            ?? NSScreen.main
            ?? NSScreen.screens.first!

        var bx: CGFloat = screen.visibleFrame.midX - bubbleWidth / 2.0 + ox
        var by: CGFloat = screen.visibleFrame.minY + 86 + oy

        let shouldScan = lastAnchorPID != anchorPid || Date().timeIntervalSince(lastScan) >= 2.5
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
        // 1. Prefer the actual AX focused window (handles multi-window & multi-desktop setups accurately)
        if AXIsProcessTrusted() {
            let appEl = AXUIElementCreateApplication(pid)
            var winObj: AnyObject?
            if AXUIElementCopyAttributeValue(appEl, kAXFocusedWindowAttribute as CFString, &winObj) == .success,
               let winRaw = winObj, let winEl = asAXElement(winRaw) {
                var posVal: AnyObject?; var sizeVal: AnyObject?
                if AXUIElementCopyAttributeValue(winEl, kAXPositionAttribute as CFString, &posVal) == .success,
                   AXUIElementCopyAttributeValue(winEl, kAXSizeAttribute as CFString, &sizeVal) == .success,
                   let pVal = posVal, let sVal = sizeVal,
                   CFGetTypeID(pVal) == AXValueGetTypeID(),
                   CFGetTypeID(sVal) == AXValueGetTypeID() {
                    var pt = CGPoint.zero; var sz = CGSize.zero
                    AXValueGetValue(unsafeBitCast(pVal, to: AXValue.self), .cgPoint, &pt)
                    AXValueGetValue(unsafeBitCast(sVal, to: AXValue.self), .cgSize, &sz)
                    if sz.width >= 240 && sz.height >= 180 {
                        return NSRect(x: pt.x, y: primaryHeight - pt.y - sz.height, width: sz.width, height: sz.height)
                    }
                }
            }
        }
        // 2. Fallback: largest visible layer-0 window belonging to pid (Electron/Fullscreen safe)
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
              let pVal = posVal, let sVal = sizeVal,
              CFGetTypeID(pVal) == AXValueGetTypeID(),
              CFGetTypeID(sVal) == AXValueGetTypeID() else { return nil }
        var pt = CGPoint.zero; var sz = CGSize.zero
        AXValueGetValue(unsafeBitCast(pVal, to: AXValue.self), .cgPoint, &pt)
        AXValueGetValue(unsafeBitCast(sVal, to: AXValue.self), .cgSize, &sz)
        guard sz.width > 160, sz.height >= 18, sz.height < 420 else { return nil }
        let rect = NSRect(x: pt.x, y: primaryHeight - pt.y - sz.height, width: sz.width, height: sz.height)
        if let wr = winRect, rect.midY > wr.minY + wr.height * 0.62 { return nil }
        return rect
    }

    private func findComposerRect(pid: pid_t, primaryHeight: CGFloat, winRect: NSRect?, allowScan: Bool) -> NSRect? {
        guard AXIsProcessTrusted() else { return nil }
        let appEl = AXUIElementCreateApplication(pid)
        if !enhancedPIDs.contains(pid) {
            AXUIElementSetAttributeValue(appEl, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
            enhancedPIDs.insert(pid)
        }

        var focused: AnyObject?
        if AXUIElementCopyAttributeValue(appEl, kAXFocusedUIElementAttribute as CFString, &focused) == .success,
           let el = focused, let axEl = asAXElement(el) {
            if let rect = axRectIfComposer(axEl, primaryHeight: primaryHeight, winRect: winRect) {
                lastComposer = axEl
                return rect
            }
            var parentObj: AnyObject?
            if AXUIElementCopyAttributeValue(axEl, kAXParentAttribute as CFString, &parentObj) == .success,
               let pEl = parentObj, let parentAX = asAXElement(pEl),
               let rect = axRectIfComposer(parentAX, primaryHeight: primaryHeight, winRect: winRect) {
                lastComposer = parentAX
                return rect
            }
        }
        guard allowScan else { return nil }

        var winObj: AnyObject?
        guard AXUIElementCopyAttributeValue(appEl, kAXFocusedWindowAttribute as CFString, &winObj) == .success,
              let winRaw = winObj, let winEl = asAXElement(winRaw) else { return nil }
        var stack: [AXUIElement] = [winEl]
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
                for k in kids.suffix(20) {
                    stack.append(k)
                }
            }
        }
        return best
    }

    private func refreshMetrics(forceSlowCache: Bool = false, includeSkills: Bool = false) {
        guard !isRefreshingInFlight else { return }
        isRefreshingInFlight = true
        if forceSlowCache { vm.isRefreshing = true }
        let script = resolvedScriptPath
        var args = [script, "--json"]
        if !includeSkills { args.append("--fast") }
        if forceSlowCache { args.append("--refresh") }

        DispatchQueue.global(qos: .utility).async { [weak self] in
            defer {
                DispatchQueue.main.async {
                    self?.isRefreshingInFlight = false
                    self?.vm.isRefreshing = false
                }
            }
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
            proc.arguments = args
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
                guard let decoded = try? JSONDecoder().decode(SnapshotV4.self, from: data) else { return }
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    let merged = decoded.mergingSkills(from: self.vm.snapshot)
                    self.vm.snapshot = merged
                    if let cfgLang = merged.config?.language, (cfgLang == "en" || cfgLang == "fr"), self.vm.lang != cfgLang {
                        self.vm.lang = cfgLang
                        UserDefaults.standard.set(cfgLang, forKey: "uc_lang")
                    }
                    let thr = merged.config?.alert_threshold_pct ?? 10.0
                    // Hysteresis: alert once per provider/window while fresh & <= thr; re-arm above thr + 5%
                    for p in merged.providers ?? [] {
                        for w in p.windows ?? [] where w.is_quota == true {
                            let key = "\(p.id)-\(w.label)"
                            if let rem = w.remaining_pct, rem > thr + 5.0 {
                                self.alertedLowKeys.remove(key)
                            }
                        }
                    }
                    if let activeAlert = merged.alerts?.first(where: { $0.is_active_provider == true && $0.is_fresh != false }) {
                        let key = "\(activeAlert.provider_id ?? "")-\(activeAlert.window ?? "")"
                        if !self.alertedLowKeys.contains(key) {
                            self.alertedLowKeys.insert(key)
                            NSSound.beep()
                        }
                    }
                    if let btn = self.statusItem.button {
                        let isLow = merged.alerts?.contains(where: { $0.is_active_provider == true && $0.is_fresh != false }) == true
                        btn.title = btn.image != nil ? (isLow ? " !" : "") : (isLow ? "UC !" : "UC")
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
            DispatchQueue.main.async { self?.refreshMetrics(forceSlowCache: false, includeSkills: true) }
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
