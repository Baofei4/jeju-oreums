/**
 * AI 연결 설정 — 이 파일 한 곳에서만 바꿉니다.
 *
 * 지금은 enabled: false (연결 안 함)라서, 결과 화면은 규칙 추천만 보여 줍니다.
 *
 * 주의: API 키는 절대 이 파일에 넣지 마세요. 이 파일은 웹사이트와 함께 공개됩니다.
 *       키는 직접 만든 서버(중계 서버)에만 두고, 여기에는 그 서버 주소만 적습니다.
 *       자세한 구조는 docs/AI연결구조.md 를 보세요.
 */
const AI_CONFIG = {
  enabled: false,                              // true 로 바꾸면 AI 추천을 요청합니다
  endpoint: "",                                // 내 중계 서버 주소 (예: "https://example.com/api/recommend")
  model: "",                                   // 중계 서버에 알려 줄 모델 이름 (서버가 정해도 됩니다)
  timeoutMs: 15000,                            // 이 시간(밀리초) 안에 답이 없으면 규칙 추천으로 대신합니다
  systemPromptUrl: "prompts/system-prompt.md"  // 고정 지시 파일 위치
};

/**
 * 오름 도우미(챗봇, chat.html) 연결 설정. AI_CONFIG 와 같은 규칙입니다. 키는 넣지 마세요.
 */
const CHAT_CONFIG = {
  enabled: false,                              // true 로 바꾸면 chat.html 이 아래 주소로 대화를 보냅니다
  endpoint: "",                                // 내 중계 서버 주소
  timeoutMs: 20000,
  systemPromptUrl: "prompts/system-prompt.md"  // B. 코스 도우미 지시가 들어 있는 파일
};
