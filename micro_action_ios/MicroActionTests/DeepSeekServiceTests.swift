import XCTest
@testable import MicroActionApp

final class DeepSeekServiceTests: XCTestCase {
    private let service = DeepSeekService()

    func testBuildChatRequestPayloadOmitsMaxTokensAndResponseFormatAndThinkingControls() {
        let models = ["deepseek-chat", "glm-5.3", "doubao-seed-1.6"]
        for model in models {
            let payload = service.buildChatRequestPayload(
                model: model,
                systemPrompt: "sys",
                userPrompt: "usr",
                temperature: 0.72
            )
            XCTAssertEqual(payload["model"] as? String, model)
            XCTAssertEqual(payload["temperature"] as? Double, 0.72)
            XCTAssertNil(payload["max_tokens"])
            XCTAssertNil(payload["response_format"])
            XCTAssertNil(payload["enable_thinking"])
            XCTAssertNil(payload["thinking"])
            XCTAssertNil(payload["reasoning_effort"])

            let messages = payload["messages"] as? [[String: String]]
            XCTAssertEqual(messages?.count, 2)
            XCTAssertEqual(messages?.first?["role"], "system")
            XCTAssertEqual(messages?.first?["content"], "sys")
            XCTAssertEqual(messages?.last?["role"], "user")
            XCTAssertEqual(messages?.last?["content"], "usr")
        }
    }

    func testBuildChatRequestPayloadOmitsTemperatureForStrictReasoningModels() {
        let strictModels = ["deepseek-reasoner", "o3-mini", "gpt-5", "o1-preview", "o4-mini"]
        for model in strictModels {
            XCTAssertTrue(service.shouldOmitTemperature(for: model))
            let payload = service.buildChatRequestPayload(
                model: model,
                systemPrompt: "sys",
                userPrompt: "usr",
                temperature: 0.65
            )
            XCTAssertEqual(payload["model"] as? String, model)
            XCTAssertNil(payload["temperature"])
            XCTAssertNil(payload["max_tokens"])
            XCTAssertNil(payload["response_format"])
        }
    }

    func testParseChatCompletionResponseStripsMultipleThinkBlocks() throws {
        let jsonString = """
        {
          "choices": [
            {
              "finish_reason": "stop",
              "message": {
                "content": "<think>第一段内部推演</think>\\n{\\"e\\":\\"先歇一会\\",\\"t\\":\\"喝口温水\\",\\"p\\":null}\\n<think>第二段复核</think>"
              }
            }
          ]
        }
        """
        let data = try XCTUnwrap(jsonString.data(using: .utf8))
        let parsed = try service.parseChatCompletionResponse(data: data)
        XCTAssertEqual(parsed, #"{"e":"先歇一会","t":"喝口温水","p":null}"#)
        XCTAssertFalse(parsed.contains("<think>"))
    }

    func testParseChatCompletionResponseKeepsContentWhenReasoningContentPresent() throws {
        let jsonString = """
        {
          "choices": [
            {
              "finish_reason": "stop",
              "message": {
                "reasoning_content": "用户今天电量很低，应优先共情而非催促。",
                "content": "连接成功"
              }
            }
          ]
        }
        """
        let data = try XCTUnwrap(jsonString.data(using: .utf8))
        let parsed = try service.parseChatCompletionResponse(data: data)
        XCTAssertEqual(parsed, "连接成功")
    }

    func testParseChatCompletionResponseReportsTransparentLengthDiagnosticWithoutSwitchModelHint() throws {
        let jsonString = """
        {
          "choices": [
            {
              "finish_reason": "length",
              "message": {
                "reasoning_content": "长思考尚未结束...",
                "content": ""
              }
            }
          ]
        }
        """
        let data = try XCTUnwrap(jsonString.data(using: .utf8))
        do {
            _ = try service.parseChatCompletionResponse(data: data)
            XCTFail("Expected ServiceError.emptyDiagnostic")
        } catch let error as DeepSeekService.ServiceError {
            let desc = error.errorDescription ?? ""
            XCTAssertTrue(desc.contains("finish_reason=length"), "实际提示: \(desc)")
            XCTAssertFalse(desc.contains("改用非思考模型"), "不应再诱导关闭思考模型: \(desc)")
        }
    }

    func testParseChatCompletionResponseRejectsUnclosedThinkWithoutFakingContent() throws {
        let jsonString = """
        {
          "choices": [
            {
              "finish_reason": "length",
              "message": {
                "content": "<think>仍在推导一半尚未输出正文"
              }
            }
          ]
        }
        """
        let data = try XCTUnwrap(jsonString.data(using: .utf8))
        do {
            _ = try service.parseChatCompletionResponse(data: data)
            XCTFail("Expected ServiceError.emptyDiagnostic for unclosed think tag")
        } catch let error as DeepSeekService.ServiceError {
            let desc = error.errorDescription ?? ""
            XCTAssertTrue(desc.contains("finish_reason=length"), "实际提示: \(desc)")
        }
    }
}
