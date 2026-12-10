pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

Singleton {
    id: root

    // ───────────── Paths & Shared State ─────────────
    readonly property string vaultDir: Quickshell.env("HOME") + "/Docs/Brain"
    readonly property string todoPath: vaultDir + "/Todo.md"
    readonly property string roadmapPath: vaultDir + "/Roadmap.md"

    property bool visible: true
    property bool pinnedTop: false
    property bool hideDoneTodos: false
    property bool expandAllRoadmap: false

    // Parsed Todo data
    property var todoSections: []   // [{ title, items: [...] }]
    property int todoTotal: 0
    property int todoDone: 0
    property string todoError: ""

    // Parsed Roadmap data
    property var roadmapPhases: []  // [{ title, status, explicitStatus, doneCount, activeCount, totalCount, items: [...] }]
    property int roadmapTotal: 0
    property int roadmapDone: 0
    property int roadmapActive: 0
    property double roadmapProgress: 0
    property string roadmapError: ""

    // Internal raw caches to avoid redundant re-parses on periodic checks
    property string _rawTodo: ""
    property string _rawRoadmap: ""
    property double _lastWriteAt: 0

    // ───────────── File Watchers ─────────────
    FileView {
        id: todoFile
        path: root.todoPath
        watchChanges: true
        atomicWrites: true
        onFileChanged: reload()
        onLoaded: {
            root.todoError = "";
            const txt = todoFile.text();
            if (txt !== root._rawTodo) {
                root._rawTodo = txt;
                root._parseTodo(txt);
            }
        }
        onLoadFailed: err => {
            root.todoError = "Missing Todo.md";
            root.todoSections = [];
            root.todoTotal = 0;
            root.todoDone = 0;
        }
    }

    FileView {
        id: roadmapFile
        path: root.roadmapPath
        watchChanges: true
        atomicWrites: true
        onFileChanged: reload()
        onLoaded: {
            root.roadmapError = "";
            const txt = roadmapFile.text();
            if (txt !== root._rawRoadmap) {
                root._rawRoadmap = txt;
                root._parseRoadmap(txt);
            }
        }
        onLoadFailed: err => {
            root.roadmapError = "Missing Roadmap.md";
            root.roadmapPhases = [];
            root.roadmapTotal = 0;
            root.roadmapDone = 0;
            root.roadmapActive = 0;
            root.roadmapProgress = 0;
        }
    }

    // Fallback poll in case an external editor performs atomic rename saves
    Timer {
        interval: 4000
        running: root.visible
        repeat: true
        onTriggered: {
            if (Date.now() - root._lastWriteAt < 800) return;
            todoFile.reload();
            roadmapFile.reload();
        }
    }

    function reloadAll() {
        root._rawTodo = "";
        root._rawRoadmap = "";
        todoFile.reload();
        roadmapFile.reload();
    }

    function openInEditor(filePath) {
        Quickshell.execDetached([
            Theme.terminal,
            "--title", "Brain Vault",
            "-e", "sh", "-c", '${EDITOR:-nvim} "$1"', "sh", filePath
        ]);
    }

    // ───────────── Markdown Helpers ─────────────
    function _frontmatterEnd(lines) {
        if (lines.length === 0 || lines[0].trim() !== "---") return 0;
        for (let i = 1; i < lines.length; i++) {
            if (lines[i].trim() === "---") return i + 1;
        }
        return 0;
    }

    function _cleanInlineMarkdown(text) {
        return text
            .replace(/`([^`]+)`/g, "$1")
            .replace(/\*\*([^*]+)\*\*/g, "$1")
            .replace(/__([^_]+)__/g, "$1")
            .replace(/\[\[([^|\]]+)\|([^\]]+)\]\]/g, "$2")
            .replace(/\[\[([^\]]+)\]\]/g, "$1")
            .replace(/\s+/g, " ")
            .trim();
    }

    // ───────────── Todo Parser & Mutator ─────────────
    function _parseTodo(raw) {
        const lines = raw.split(/\r?\n/);
        const start = _frontmatterEnd(lines);
        let inCode = false;

        const sections = [];
        let currentSection = null;
        let total = 0;
        let done = 0;

        function ensureSection(title) {
            if (!currentSection || currentSection.title !== title) {
                currentSection = { title: title, items: [] };
                sections.push(currentSection);
            }
        }

        for (let i = start; i < lines.length; i++) {
            const line = lines[i];
            const trimmed = line.trim();

            if (trimmed.startsWith("```")) {
                inCode = !inCode;
                continue;
            }
            if (inCode || trimmed === "") continue;

            // Skip top-level H1 (# To-Do)
            const hMatch = trimmed.match(/^(#{2,3})\s+(.+)$/);
            if (hMatch) {
                ensureSection(_cleanInlineMarkdown(hMatch[2]));
                continue;
            }

            const taskMatch = line.match(/^(\s*)[-*]\s+\[([ xX/])\]\s+(.+)$/);
            if (!taskMatch) continue;

            if (!currentSection) ensureSection("Tasks");

            const indent = taskMatch[1].length >= 2 ? 1 : 0;
            const mark = taskMatch[2];
            const state = (mark === "x" || mark === "X") ? "done" : (mark === "/" ? "active" : "todo");
            let body = taskMatch[3].trim();

            let priority = "normal";
            if (/(?:^|\s)(?:#urgent|#p1|\[!\]|!!|⏫)(?:\s|$)/i.test(body))
                priority = "urgent";
            else if (/(?:^|\s)(?:#high|#p2|🔼)(?:\s|$)/i.test(body))
                priority = "high";

            // Extract inline #tags while preserving readability
            const tags = [];
            body = body.replace(/(?:^|\s)#([a-zA-Z0-9/_-]+)/g, (full, tag) => {
                const lower = tag.toLowerCase();
                if (lower !== "urgent" && lower !== "high" && lower !== "p1" && lower !== "p2") {
                    if (tags.length < 3) tags.push("#" + tag);
                }
                return " ";
            });
            body = body.replace(/(?:\[!\]|!!|⏫|🔼)/g, " ");
            body = _cleanInlineMarkdown(body);

            total++;
            if (state === "done") done++;

            currentSection.items.push({
                lineIndex: i,
                text: body,
                state: state,
                done: state === "done",
                priority: priority,
                tags: tags,
                indent: indent
            });
        }

        // Drop empty sections (e.g. a heading with no tasks)
        root.todoSections = sections.filter(s => s.items.length > 0);
        root.todoTotal = total;
        root.todoDone = done;
    }

    function toggleTodo(lineIndex, cycleActive) {
        const raw = root._rawTodo || todoFile.text();
        if (!raw) return;
        const lines = raw.split(/\r?\n/);
        if (lineIndex < 0 || lineIndex >= lines.length) return;

        const m = lines[lineIndex].match(/^(\s*[-*]\s+\[)([ xX/])(\].*)$/);
        if (!m) return;

        const cur = m[2];
        let next = " ";
        if (cycleActive) {
            next = (cur === " ") ? "/" : (cur === "/" ? "x" : " ");
        } else {
            next = (cur === "x" || cur === "X") ? " " : "x";
        }

        lines[lineIndex] = m[1] + next + m[3];
        const updated = lines.join("\n");
        root._lastWriteAt = Date.now();
        root._rawTodo = updated;
        root._parseTodo(updated);
        todoFile.setText(updated);
    }

    // ───────────── Roadmap Parser & Mutator ─────────────
    function _normalizePhaseStatus(rawTag) {
        const s = rawTag.toLowerCase();
        if (s === "done" || s === "complete" || s === "completed") return "done";
        if (s === "active" || s === "in-progress" || s === "current" || s === "wip") return "active";
        if (s === "next" || s === "upcoming") return "next";
        if (s === "later" || s === "planned" || s === "backlog") return "later";
        return "";
    }

    function _parseRoadmap(raw) {
        const lines = raw.split(/\r?\n/);
        const start = _frontmatterEnd(lines);
        let inCode = false;

        const phases = [];
        let current = null;
        let totalAll = 0;
        let doneAll = 0;
        let activeAll = 0;

        for (let i = start; i < lines.length; i++) {
            const line = lines[i];
            const trimmed = line.trim();

            if (trimmed.startsWith("```")) {
                inCode = !inCode;
                continue;
            }
            if (inCode || trimmed === "") continue;

            const hMatch = trimmed.match(/^##\s+(.+)$/);
            if (hMatch) {
                let title = hMatch[1].trim();
                let explicitStatus = "";

                // Match trailing `[status]`, [status], or #status
                const statusMatch = title.match(/(?:`\[([a-zA-Z-]+)\]`|\[([a-zA-Z-]+)\]|#([a-zA-Z-]+))\s*$/);
                if (statusMatch) {
                    const candidate = statusMatch[1] || statusMatch[2] || statusMatch[3];
                    const norm = _normalizePhaseStatus(candidate);
                    if (norm !== "") {
                        explicitStatus = norm;
                        title = title.slice(0, statusMatch.index).trim();
                    }
                }

                current = {
                    title: _cleanInlineMarkdown(title),
                    status: explicitStatus,
                    explicitStatus: explicitStatus !== "",
                    doneCount: 0,
                    activeCount: 0,
                    totalCount: 0,
                    items: []
                };
                phases.push(current);
                continue;
            }

            if (!current) continue;

            const cbMatch = line.match(/^\s*[-*]\s+\[([ xX/])\]\s+(.+)$/);
            if (cbMatch) {
                const mark = cbMatch[1];
                const state = (mark === "x" || mark === "X") ? "done" : (mark === "/" ? "active" : "todo");
                current.totalCount++;
                totalAll++;
                if (state === "done") {
                    current.doneCount++;
                    doneAll++;
                } else if (state === "active") {
                    current.activeCount++;
                    activeAll++;
                }
                current.items.push({
                    lineIndex: i,
                    text: _cleanInlineMarkdown(cbMatch[2]),
                    state: state,
                    isCheckbox: true
                });
                continue;
            }

            const bulletMatch = line.match(/^\s*[-*]\s+(.+)$/);
            if (bulletMatch) {
                current.totalCount++;
                totalAll++;
                current.items.push({
                    lineIndex: i,
                    text: _cleanInlineMarkdown(bulletMatch[1]),
                    state: "todo",
                    isCheckbox: false
                });
            }
        }

        // Infer status for phases without explicit tag
        for (let p = 0; p < phases.length; p++) {
            const ph = phases[p];
            if (!ph.explicitStatus) {
                if (ph.totalCount > 0 && ph.doneCount === ph.totalCount) ph.status = "done";
                else if (ph.doneCount > 0 || ph.activeCount > 0) ph.status = "active";
                else ph.status = "later";
            }
        }

        root.roadmapPhases = phases;
        root.roadmapTotal = totalAll;
        root.roadmapDone = doneAll;
        root.roadmapActive = activeAll;
        root.roadmapProgress = totalAll > 0 ? (doneAll + activeAll * 0.5) / totalAll : 0;
    }

    function cycleRoadmapItem(lineIndex) {
        const raw = root._rawRoadmap || roadmapFile.text();
        if (!raw) return;
        const lines = raw.split(/\r?\n/);
        if (lineIndex < 0 || lineIndex >= lines.length) return;

        const m = lines[lineIndex].match(/^(\s*[-*]\s+\[)([ xX/])(\].*)$/);
        if (!m) return;

        const cur = m[2];
        const next = (cur === " ") ? "/" : (cur === "/" ? "x" : " ");
        lines[lineIndex] = m[1] + next + m[3];

        const updated = lines.join("\n");
        root._lastWriteAt = Date.now();
        root._rawRoadmap = updated;
        root._parseRoadmap(updated);
        roadmapFile.setText(updated);
    }
}
