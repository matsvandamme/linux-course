import Testing
@testable import CourseKit

struct MarkdownBlockParserTests {
    func parse(_ text: String) -> MarkdownBlockParser.Result { MarkdownBlockParser().parse(text) }

    @Test func headingsAndParagraphs() {
        let result = parse("# Title\n\nFirst line\ncontinues here.\n\n## Section\nBody")
        #expect(result.issues.isEmpty)
        #expect(result.blocks == [
            .heading(level: 1, text: "Title"),
            .paragraph("First line continues here."),
            .heading(level: 2, text: "Section"),
            .paragraph("Body"),
        ])
    }

    @Test func fencedCodeKeepsContentVerbatim() {
        let result = parse("```console verify=output\n$ echo  hi\nhi\n```")
        guard case .code(let block) = result.blocks.first else { Issue.record("no code block"); return }
        #expect(block.language == .console)
        #expect(block.verifiesOutput)
        #expect(block.content == "$ echo  hi\nhi")
        #expect(block.runnableText == "echo  hi")
    }

    @Test func unclosedFenceIsReported() {
        #expect(parse("```bash\nls").issues.map(\.message) == ["unclosed code fence"])
    }

    @Test func exerciseDirectives() {
        let result = parse("Intro\n\n::exercise[make-dir]\n\nOutro")
        #expect(result.blocks == [.paragraph("Intro"), .exercise(id: "make-dir"), .paragraph("Outro")])
    }

    @Test func calloutsAndQuotes() {
        let result = parse("> [!TIP]\n> Use **Tab**.\n\n> plain quote")
        #expect(result.blocks == [
            .callout(.tip, [.paragraph("Use **Tab**.")]),
            .quote([.paragraph("plain quote")]),
        ])
        #expect(parse("> [!DANGER]\n> x").issues.count == 1)
    }

    @Test func limitationCallout() {
        guard case .callout(.limitation, _) = parse("> [!LIMITATION]\n> Can't load modules here.").blocks.first else {
            Issue.record("expected limitation callout"); return
        }
    }

    @Test func nestedLists() {
        let result = parse("- one\n- two\n  - two-a\n  - two-b\n- three\n\n1. first\n2. second")
        #expect(result.issues.isEmpty)
        #expect(result.blocks.count == 2)
        guard case .list(let bullets) = result.blocks[0], case .list(let numbers) = result.blocks[1] else {
            Issue.record("expected two lists"); return
        }
        #expect(!bullets.ordered)
        #expect(bullets.items.map(\.text) == ["one", "two", "three"])
        #expect(bullets.items[1].children?.items.map(\.text) == ["two-a", "two-b"])
        #expect(numbers.ordered && numbers.start == 1)
        #expect(numbers.items.map(\.text) == ["first", "second"])
    }

    @Test func listsDeeperThanTwoLevelsAreReported() {
        let result = parse("- a\n  - b\n    - c")
        #expect(result.issues.contains { $0.message.contains("two levels") })
    }

    @Test func tables() {
        let result = parse("| Key | Meaning |\n|:---|---:|\n| `a\\|b` | pipe |\n| x | y |")
        #expect(result.issues.isEmpty)
        #expect(result.blocks == [.table(MarkdownTable(
            header: ["Key", "Meaning"], alignments: [.leading, .trailing],
            rows: [["`a|b`", "pipe"], ["x", "y"]]
        ))])
    }

    @Test func rules() {
        #expect(parse("a\n\n---\n\nb").blocks == [.paragraph("a"), .rule, .paragraph("b")])
    }

    @Test func unsupportedConstructsAreReported() {
        #expect(parse("Title\n=====").issues.contains { $0.message.contains("setext") })
        #expect(parse("<div>hi</div>").issues.contains { $0.message.contains("HTML") })
        #expect(parse("![alt](x.png)").issues.contains { $0.message.contains("images") })
        #expect(parse("##### Deep").issues.contains { $0.message.contains("####") })
    }

    @Test func issueLineNumbersAreOneBased() {
        let result = parse("# T\n\n```bash\nls")
        #expect(result.issues.first?.line == 3)
    }
}
