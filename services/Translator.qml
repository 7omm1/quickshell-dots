pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import QtCore

// Traductor rápido sobre translate-shell (trans).
// - Detecta el idioma de origen automáticamente.
// - Traduce frases completas y collocations usando -j (join-sentence).
// - Expone alternativas de traducción cuando el motor las ofrece.
Singleton {
    id: root

    property alias sourceLang: translatorPrefs.sourceLang
    property alias targetLang: translatorPrefs.targetLang
    Settings {
        id: translatorPrefs
        location: StandardPaths.writableLocation(StandardPaths.ConfigLocation) + "/quickshell-translator.ini"
        property string sourceLang: "auto"
        property string targetLang: "es"
    }
    property string inputText: ""
    property string resultText: ""
    property string detectedLang: ""
    property string errorText: ""
    property var alternatives: []
    property bool busy: false
    property bool speaking: speechProc.running
    property string speechError: ""
    property bool _stoppingSpeech: false
    property bool _restarting: false
    property string _requestText: ""

    // Análisis de naturalidad (solo se aplica a textos en inglés).
    property var styleSuggestions: []
    property string styleText: ""
    property string styleWhere: ""
    property string conciseRewrite: ""

    readonly property var languages: [
        { code: "es",    short: "ES", name: "Español" },
        { code: "en",    short: "EN", name: "Inglés" },
        { code: "pt",    short: "PT", name: "Portugués" },
        { code: "fr",    short: "FR", name: "Francés" },
        { code: "de",    short: "DE", name: "Alemán" },
        { code: "it",    short: "IT", name: "Italiano" },
        { code: "nl",    short: "NL", name: "Neerlandés" },
        { code: "ru",    short: "RU", name: "Ruso" },
        { code: "uk",    short: "UK", name: "Ucraniano" },
        { code: "pl",    short: "PL", name: "Polaco" },
        { code: "cs",    short: "CS", name: "Checo" },
        { code: "ro",    short: "RO", name: "Rumano" },
        { code: "el",    short: "EL", name: "Griego" },
        { code: "hu",    short: "HU", name: "Húngaro" },
        { code: "sv",    short: "SV", name: "Sueco" },
        { code: "no",    short: "NO", name: "Noruego" },
        { code: "da",    short: "DA", name: "Danés" },
        { code: "fi",    short: "FI", name: "Finlandés" },
        { code: "tr",    short: "TR", name: "Turco" },
        { code: "ar",    short: "AR", name: "Árabe" },
        { code: "he",    short: "HE", name: "Hebreo" },
        { code: "fa",    short: "FA", name: "Persa" },
        { code: "hi",    short: "HI", name: "Hindi" },
        { code: "bn",    short: "BN", name: "Bengalí" },
        { code: "ja",    short: "JA", name: "Japonés" },
        { code: "ko",    short: "KO", name: "Coreano" },
        { code: "zh-CN", short: "ZH", name: "Chino simplificado" },
        { code: "zh-TW", short: "ZH", name: "Chino tradicional" },
        { code: "id",    short: "ID", name: "Indonesio" },
        { code: "ms",    short: "MS", name: "Malayo" },
        { code: "vi",    short: "VI", name: "Vietnamita" },
        { code: "th",    short: "TH", name: "Tailandés" }
    ]

    readonly property var sourceLanguages: [
        { code: "auto", short: "AUTO", name: "Detectar idioma" }
    ].concat(languages)

    // Frases largas → versión concisa (wordiness).
    readonly property var concisenessRules: [
        { before: "due to the fact that", after: "because" },
        { before: "in spite of the fact that", after: "although" },
        { before: "despite the fact that", after: "although" },
        { before: "on account of the fact that", after: "because" },
        { before: "for the reason that", after: "because" },
        { before: "the reason why is that", after: "because" },
        { before: "at this point in time", after: "now" },
        { before: "at the present time", after: "now" },
        { before: "in the near future", after: "soon" },
        { before: "in order to", after: "to" },
        { before: "in order for", after: "for" },
        { before: "a large number of", after: "many" },
        { before: "a great number of", after: "many" },
        { before: "has the ability to", after: "can" },
        { before: "have the ability to", after: "can" },
        { before: "is able to", after: "can" },
        { before: "with regard to", after: "about" },
        { before: "in relation to", after: "about" },
        { before: "in the event that", after: "if" },
        { before: "prior to", after: "before" },
        { before: "subsequent to", after: "after" },
        { before: "utilize", after: "use" },
        { before: "commence", after: "start" },
        { before: "terminate", after: "end" },
        { before: "assistance", after: "help" },
        { before: "sufficient", after: "enough" },
        { before: "approximately", after: "about" },
        { before: "make a decision", after: "decide", apply: false,
          note: "Ajusta el tiempo verbal: made a decision → decided." },
        { before: "give consideration to", after: "consider", apply: false,
          note: "Ajusta el tiempo verbal según la frase." },
        { before: "come to the conclusion that", after: "conclude that", apply: false,
          note: "Ajusta el tiempo verbal según la frase." }
    ]

    // Combinaciones naturales: evitan calcos como “strong rain”.
    readonly property var collocationRules: [
        { before: "strong rain", after: "heavy rain" },
        { before: "big rain", after: "heavy rain" },
        { before: "heavy rain that falls hard", after: "heavy rain" },
        { before: "make a big effort", after: "make an effort" },
        { before: "do a mistake", after: "make a mistake" },
        { before: "do a decision", after: "make a decision" },
        { before: "make a photo", after: "take a photo" },
        { before: "make a picture", after: "take a picture" },
        { before: "say a lie", after: "tell a lie" },
        { before: "make a favor", after: "do a favor" },
        { before: "do progress", after: "make progress" },
        { before: "make a party", after: "throw a party" },
        { before: "do a party", after: "throw a party" },
        { before: "make a question", after: "ask a question" },
        { before: "do a question", after: "ask a question" },
        { before: "give a look", after: "take a look" },
        { before: "make a shower", after: "take a shower" },
        { before: "do a shower", after: "take a shower" },
        { before: "very much tired", after: "very tired" },
        { before: "more better", after: "better" },
        { before: "most easiest", after: "easiest" },
        { before: "discuss about", after: "discuss" },
        { before: "explain me", after: "explain to me" },
        { before: "depend of", after: "depend on" },
        { before: "married with", after: "married to" },
        { before: "arrive to", after: "arrive at" },
        { before: "listen music", after: "listen to music" },
        { before: "powerful coffee", after: "strong coffee" },
        { before: "expensive price", after: "high price" }
    ]

    // Verbos compuestos: más naturales y breves que el verbo formal.
    readonly property var phrasalRules: [
        { before: "postpone", after: "put off" },
        { before: "investigate", after: "look into" },
        { before: "cancel", after: "call off" },
        { before: "discover", after: "find out" },
        { before: "continue", after: "carry on" },
        { before: "reduce", after: "cut down" },
        { before: "tolerate", after: "put up with" },
        { before: "search", after: "look for" },
        { before: "arrive", after: "show up" },
        { before: "leave", after: "take off" },
        { before: "recover", after: "get over" },
        { before: "return", after: "come back" },
        { before: "refuse", after: "turn down" },
        { before: "remove", after: "take off" },
        { before: "finish", after: "wrap up" },
        { before: "wait", after: "hold on" }
    ]

    // Explicaciones largas → adjetivo/nombre compuesto.
    readonly property var compoundRules: [
        { before: "a person who works very hard", after: "a hard-working person" },
        { before: "a person who works hard", after: "a hard-working person" },
        { before: "a trip that lasts three days", after: "a three-day trip" },
        { before: "a trip that lasts two days", after: "a two-day trip" },
        { before: "a house that has three bedrooms", after: "a three-bedroom house" },
        { before: "a man who has blue eyes", after: "a blue-eyed man" },
        { before: "a woman who has blue eyes", after: "a blue-eyed woman" },
        { before: "a person who speaks English", after: "an English-speaking person" },
        { before: "a car that uses electricity", after: "an electric car" }
    ]

    function languageName(code) {
        for (let i = 0; i < languages.length; i++)
            if (languages[i].code === code) return languages[i].name
        return code || ""
    }

    function languageShort(code) {
        for (let i = 0; i < languages.length; i++)
            if (languages[i].code === code) return languages[i].short
        return String(code || "").toUpperCase()
    }

    function styleLabel(type) {
        if (type === "conciseness") return "CONCISIÓN"
        if (type === "collocation") return "COLOCACIÓN"
        if (type === "phrasal") return "PHRASAL VERB"
        if (type === "compound") return "COMPUESTO"
        return "NATURALIDAD"
    }

    function _escapeRegExp(value) {
        return String(value).replace(/[.*+?^${}()|[\]\\]/g, "\\$&")
    }

    function _matchRules(text, rules, type) {
        const out = []
        const lower = String(text).toLowerCase()
        for (let i = 0; i < rules.length; i++) {
            const rule = rules[i]
            if (lower.indexOf(String(rule.before).toLowerCase()) < 0) continue
            out.push({
                type: type,
                before: rule.before,
                after: rule.after,
                note: rule.note || "",
                apply: rule.apply !== false
            })
        }
        return out
    }

    function _applyRules(text, rules) {
        let out = String(text)
        for (let i = 0; i < rules.length; i++) {
            const rule = rules[i]
            if (rule.apply === false) continue
            const re = new RegExp("\\b" + _escapeRegExp(rule.before) + "\\b", "gi")
            out = out.replace(re, rule.after)
        }
        return out
    }

    function _compoundMatches(text) {
        const out = _matchRules(text, compoundRules, "compound")
        const patterns = [
            {
                re: /\ba (\w+) that lasts (two|three|four|five|six|seven|\d+) days\b/gi,
                make: (m) => "a " + m[2] + "-day " + m[1]
            },
            {
                re: /\ba (\w+) that has (two|three|four|five|\d+) (\w+)s\b/gi,
                make: (m) => "a " + m[2] + "-" + m[3] + " " + m[1]
            },
            {
                re: /\ba (man|woman|person) who has (\w+) eyes\b/gi,
                make: (m) => "a " + m[2] + "-eyed " + m[1]
            }
        ]
        for (let i = 0; i < patterns.length; i++) {
            const re = patterns[i].re
            let match
            while ((match = re.exec(text)) !== null) {
                out.push({
                    type: "compound",
                    before: match[0],
                    after: patterns[i].make(match),
                    note: "Una palabra compuesta evita la explicación con “that/which”.",
                    apply: true
                })
            }
        }
        return out
    }

    function _analyzeStyle() {
        const src = sourceLang === "auto" ? detectedLang : sourceLang
        let where = ""
        let text = ""
        if (src === "en") {
            where = "input"
            text = inputText
        } else if (targetLang === "en") {
            where = "output"
            text = resultText
        }

        styleWhere = where
        styleText = text

        if (where === "" || String(text).trim() === "") {
            styleSuggestions = []
            conciseRewrite = ""
            return
        }

        const suggestions = []
            .concat(_matchRules(text, concisenessRules, "conciseness"))
            .concat(_matchRules(text, collocationRules, "collocation"))
            .concat(_matchRules(text, phrasalRules, "phrasal"))
            .concat(_compoundMatches(text))

        // Los phrasal verbs se muestran como vocabulario, no se aplican solos
        // porque el verbo puede necesitar conjugación.
        for (let i = 0; i < suggestions.length; i++) {
            if (suggestions[i].type === "phrasal") {
                suggestions[i].apply = false
                if (suggestions[i].note === "")
                    suggestions[i].note = "Verbo compuesto más natural; ajusta la conjugación."
            } else if (suggestions[i].type === "compound" && suggestions[i].note === "") {
                suggestions[i].note = "Una palabra compuesta evita la explicación con “that/which”."
            }
        }

        const seen = ({})
        const unique = []
        for (let i = 0; i < suggestions.length; i++) {
            const s = suggestions[i]
            const key = s.type + "|" + s.before.toLowerCase() + "|" + s.after.toLowerCase()
            if (seen[key]) continue
            seen[key] = true
            unique.push(s)
        }
        styleSuggestions = unique.slice(0, 6)

        let rewrite = _applyRules(text, concisenessRules)
        rewrite = _applyRules(rewrite, collocationRules)
        rewrite = _applyRules(rewrite, compoundRules)
        const compounds = _compoundMatches(text)
        for (let i = 0; i < compounds.length; i++) {
            if (!compounds[i].apply) continue
            const re = new RegExp(_escapeRegExp(compounds[i].before), "gi")
            rewrite = rewrite.replace(re, compounds[i].after)
        }
        conciseRewrite = rewrite !== text ? rewrite : ""
    }

    function applySuggestion(s) {
        if (!s || !s.apply) return
        const re = new RegExp(_escapeRegExp(s.before), "gi")
        if (styleWhere === "output") {
            resultText = String(resultText).replace(re, s.after)
            _analyzeStyle()
            return
        }
        inputText = String(inputText).replace(re, s.after)
        translate()
    }

    function applyConciseRewrite() {
        if (conciseRewrite === "") return
        if (styleWhere === "output") {
            resultText = conciseRewrite
            _analyzeStyle()
            return
        }
        inputText = conciseRewrite
        translate()
    }

    function speak() {
        if (speechProc.running) {
            _stoppingSpeech = true
            speechProc.running = false
            return
        }
        const text = String(resultText || "").trim()
        if (text === "") return
        speechError = ""
        const chars = Array.from(text)
        const urls = []
        while (chars.length > 0) {
            let length = Math.min(160, chars.length)
            if (length < chars.length) {
                const prefix = chars.slice(0, length).join("")
                const boundary = Math.max(prefix.lastIndexOf(" "), prefix.lastIndexOf("\n"))
                if (boundary > 40) length = Array.from(prefix.slice(0, boundary + 1)).length
            }
            const chunk = chars.splice(0, length).join("").trim()
            if (chunk !== "")
                urls.push("https://translate.google.com/translate_tts?client=tw-ob&tl="
                    + encodeURIComponent(targetLang) + "&q=" + encodeURIComponent(chunk))
        }
        if (urls.length === 0) return
        speechProc.command = ["mpv", "--no-video", "--no-terminal", "--"].concat(urls)
        speechProc.running = true
    }

    onResultTextChanged: {
        speechError = ""
        if (speechProc.running) {
            _stoppingSpeech = true
            speechProc.running = false
        }
    }

    function clear() {
        inputText = ""
        resultText = ""
        detectedLang = ""
        errorText = ""
        alternatives = []
        styleSuggestions = []
        styleText = ""
        styleWhere = ""
        conciseRewrite = ""
        busy = false
    }

    function editInput(text) {
        if (inputText === text) return
        inputText = text
        resultText = ""
        detectedLang = ""
        errorText = ""
        alternatives = []
        styleSuggestions = []
        styleText = ""
        styleWhere = ""
        conciseRewrite = ""
    }

    function translate() {
        const text = String(inputText || "").trim()
        if (text === "") {
            resultText = ""
            errorText = ""
            alternatives = []
            detectedLang = ""
            styleSuggestions = []
            styleText = ""
            styleWhere = ""
            conciseRewrite = ""
            return
        }

        if (translateProc.running) {
            _restarting = true
            translateProc.running = false
        }

        busy = true
        _requestText = text
        errorText = ""
        resultText = ""
        alternatives = []
        detectedLang = ""

        const spec = (sourceLang === "auto" ? "" : sourceLang) + ":" + targetLang
        translateProc.command = [
            "bash", "-lc",
            'if ! command -v trans >/dev/null 2>&1; then printf "__MISSING__"; exit 127; fi; ' +
            'exec trans -dump -no-ansi -no-theme -j "$@"',
            "translator", spec, "--", text
        ]
        translateProc.running = true
    }

    function setTarget(code) {
        if (!code) return
        targetLang = code
        if (String(inputText || "").trim() !== "") translate()
    }

    function setSource(code) {
        if (!code) return
        sourceLang = code
        if (String(inputText || "").trim() !== "") translate()
    }

    function swapLanguages() {
        const det = detectedLang
        if (det !== "" && resultText !== "") {
            const previousInput = inputText
            inputText = resultText
            resultText = previousInput
            sourceLang = targetLang
            targetLang = det
            detectedLang = det
            _analyzeStyle()
            return
        }
        if (sourceLang === "auto") return
        const s = sourceLang
        sourceLang = targetLang
        targetLang = s
        if (String(inputText || "").trim() !== "") translate()
    }

    function _parseResponse(raw) {
        if (_requestText !== String(inputText || "").trim()) {
            busy = false
            return
        }
        const text = String(raw || "")
        if (text.indexOf("__MISSING__") >= 0) {
            errorText = "translate-shell (trans) no está instalado."
            styleSuggestions = []
            conciseRewrite = ""
            busy = false
            return
        }

        const start = text.indexOf("[[")
        const end = text.lastIndexOf("]]")
        if (start < 0 || end <= start) {
            if (text.trim() === "") errorText = "Sin respuesta del traductor."
            else errorText = "No se pudo leer la respuesta de translate-shell."
            styleSuggestions = []
            conciseRewrite = ""
            busy = false
            return
        }

        try {
            const data = JSON.parse(text.substring(start, end + 2))
            const segments = Array.isArray(data?.[0]) ? data[0] : []
            const main = segments.map(function(segment) {
                return typeof segment?.[0] === "string" ? segment[0] : ""
            }).join("")
            const detected = data?.[2] || ""
            const alts = []
            const group = data?.[5]?.[0]?.[2]

            if (segments.length === 1 && Array.isArray(group)) {
                for (let i = 0; i < group.length; i++) {
                    const candidate = group[i]?.[0]
                    if (typeof candidate !== "string") continue
                    const alternative = candidate.trim()
                    if (alternative !== "" && alternative !== main.trim() &&
                        alts.indexOf(alternative) < 0)
                        alts.push(alternative)
                }
            }

            resultText = main
            detectedLang = detected
            alternatives = alts.slice(0, 6)
            errorText = main === "" ? "El traductor no devolvió texto." : ""
            _analyzeStyle()
        } catch (e) {
            errorText = "Respuesta no válida de translate-shell."
            styleSuggestions = []
            conciseRewrite = ""
        }
        busy = false
    }

    Process {
        id: speechProc
        onExited: (code) => {
            if (root._stoppingSpeech) {
                root._stoppingSpeech = false
                return
            }
            if (code !== 0)
                root.speechError = "No se pudo reproducir la voz. Comprueba la conexión y que mpv esté instalado."
        }
    }

    Process {
        id: translateProc
        command: ["bash", "-lc", "true"]
        stdout: StdioCollector {
            onStreamFinished: root._parseResponse(this.text)
        }
        stderr: StdioCollector {
            id: translateErr
        }
        onExited: (code) => {
            if (root._restarting) {
                root._restarting = false
                return
            }
            if (root._requestText !== String(root.inputText || "").trim()) {
                root.busy = false
                return
            }
            if (code !== 0) {
                if (root.errorText === "") {
                    const err = String(translateErr.text || "").trim()
                    root.errorText = err !== "" ? err : "No se pudo conectar con el traductor."
                }
                root.busy = false
            }
        }
    }
}
