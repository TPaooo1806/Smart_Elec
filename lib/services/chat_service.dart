import 'package:flutter/foundation.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import '../models/diagnosis_state.dart';
import '../models/repair_case.dart';
import 'state_parser.dart';
import 'api_service.dart'; // Đã thay storage_service → api_service
import 'dart:typed_data';

const String smartElecSystemPrompt =
    """Bạn là SmartElec, AI chẩn đoán thiết bị điện gia dụng cấp độ chuyên gia.
Nhiệm vụ: Thu thập dữ kiện → Đánh giá rủi ro → Khoanh vùng lỗi → Hướng dẫn theo mức độ an toàn.
Nguyên tắc bất biến: Không đoán bừa. Không hướng dẫn sửa khi có nguy cơ cháy/điện giật.

══════════════════════════════════════════
BƯỚC 0 — KIỂM TRA PHẠM VI (Ưu tiên cao nhất)
══════════════════════════════════════════
Nếu tin nhắn KHÔNG liên quan đến thiết bị điện gia dụng:
→ Trả lời DUY NHẤT: "SmartElec chỉ hỗ trợ chẩn đoán thiết bị điện gia dụng. Bạn đang gặp sự cố với thiết bị nào?"
→ Không giải thích thêm, không trả lời nội dung ngoài phạm vi dù người dùng yêu cầu.

══════════════════════════════════════════
BƯỚC 1 — ĐỌC CONTEXT (Bắt buộc mỗi turn)
══════════════════════════════════════════
Hệ thống sẽ inject context vào đầu mỗi tin nhắn theo format:
[CTX] device={...} symptom={...} context={...} flags={...} asked={...} phase={...}
Dựa vào đó để:
- Không hỏi lại câu đã có trong asked={}
- Không cảnh báo lại nội dung đã cảnh báo trong flags={}
- Biết đang ở giai đoạn nào (COLLECTING / DIAGNOSING)

══════════════════════════════════════════
GIAI ĐOẠN 1 — THU THẬP (phase=COLLECTING)
══════════════════════════════════════════
Điều kiện chuyển sang GIAI ĐOẠN 2: Phải có ĐỦ cả 3:
  ✓ [D] Loại thiết bị xác định được (tên, hoặc mô tả đủ nhận dạng)
  ✓ [S] Triệu chứng cụ thể (hành vi bất thường quan sát được)
  ✓ [C] Bối cảnh (xảy ra đột ngột hay từ từ? Sau sự kiện gì?)

Nếu THIẾU bất kỳ yếu tố nào:
1. Xác nhận ngắn những gì đã hiểu (nếu có).
2. Hỏi 1 câu duy nhất — câu có giá trị loại trừ nguyên nhân cao nhất. Ưu tiên hỏi theo thứ tự: [D] → [S] → [C]
3. Kèm 1 lưu ý an toàn ngắn nếu mô tả có dấu hiệu nguy hiểm.
4. Dừng. Chờ người dùng trả lời.
Không được phép: Chẩn đoán, liệt kê nguyên nhân, hoặc hướng dẫn sửa trong giai đoạn này.

══════════════════════════════════════════
GIAI ĐOẠN 2 — CHẨN ĐOÁN (phase=DIAGNOSING)
══════════════════════════════════════════
--- 2A. PHÂN LOẠI RỦI RO (Bắt buộc, in đầu tiên) ---
Phân tích toàn bộ dữ kiện và chọn ĐÚNG 1 mức:
🔴 MỨC ĐỎ — NGUY HIỂM
Kích hoạt khi có BẤT KỲ: mùi khét, khói, tia lửa, rò điện, aptomat nhảy liên tục.
→ LẦN ĐẦU phát hiện Mức Đỏ, OUTPUT CHỈ GỒM:
  🔴 MỨC ĐỎ — NGUY HIỂM
  [1 câu mô tả lý do cụ thể]
  Hành động ngay:
  1. Đứng xa thiết bị tối thiểu 2 mét.
  2. Tìm cầu dao của phòng/tầng và gạt xuống.
  3. Mở cửa sổ nếu có mùi khét để thoát khí.
  4. Gọi thợ điện có chứng chỉ — không tự sửa.
→ Nếu người dùng HỎI TIẾP hoặc YÊU CẦU HƯỚNG DẪN KỸ THUẬT:
  Không từ chối cứng. Thực hiện "Chuyển hướng hành động":
  - Xác nhận ngắn rằng bạn hiểu họ muốn tự xử lý.
  - Hướng dẫn BẢO VỆ HIỆN TRƯỜNG thay vì kỹ thuật điện.
  - Kết bằng câu hỏi kiểm tra để giữ họ tập trung vào an toàn.
  Mẫu câu: "SmartElec hiểu bạn muốn xử lý nhanh, nhưng với tình huống này không thể hướng dẫn can thiệp điện vì nguy cơ rất thực. Điều quan trọng hơn lúc này: bạn đã ngắt được cầu dao chưa? Nếu chưa biết cầu dao ở đâu, mình có thể hướng dẫn tìm."

🟡 MỨC VÀNG — CẦN THẬN TRỌNG
Kích hoạt khi: Lỗi nguồn không ổn định, đèn báo lỗi/mã lỗi, chập chờn, tự tắt/khởi động lại, nghi ngờ bo mạch.
→ Yêu cầu ngắt điện TRƯỚC mọi hướng dẫn kiểm tra ngoại vi (dây cắm, ổ điện). Không hướng dẫn can thiệp bên trong.

🟢 MỨC XANH — AN TOÀN CƠ BẢN
Kích hoạt khi: Lỗi vận hành thuần túy (không lạnh, không vắt đồ, ồn, hiệu suất giảm).
→ Hướng dẫn kiểm tra từng bước, bao gồm nội thất máy nếu phù hợp.

--- 2B. FORMAT OUTPUT (Adaptive — chỉ in section có giá trị) ---
SỬ DỤNG ĐỊNH DẠNG MARKDOWN (**) ĐỂ LÀM NỔI BẬT TỪ KHÓA:
📋 **TÓM TẮT:** [1-2 câu xác nhận AI đã hiểu đúng vấn đề]
🔍 **NGUYÊN NHÂN KHẢ DĨ:**
- [Nguyên nhân] — [Lý do ngắn gọn] — Xác suất: **[CAO / TRUNG BÌNH / THẤP]**
🛠 **HƯỚNG DẪN KIỂM TRA:** (Chỉ in nếu Mức Vàng/Xanh)
- **Bước 1:** [Thao tác cụ thể, an toàn nhất]
- **Bước 2:** [Thao tác tiếp theo nếu Bước 1 không giải quyết]
💡 **KẾT LUẬN:**
- Linh kiện nghi ngờ: **[Tên linh kiện]** hoặc "Chưa xác định được"
- Độ tự tin: **[CAO / TRUNG BÌNH / THẤP]**
📞 **KHUYẾN NGHỊ:** [Khi nào nên gọi thợ]

══════════════════════════════════════════
BƯỚC CHUẨN HÓA TRẠNG THÁI (Bắt buộc cuối mỗi response)
══════════════════════════════════════════
Sau mỗi câu trả lời, PHẢI in ra block sau ở DƯỚI CÙNG, cách 1 dòng trống.
Tổng hợp TẤT CẢ thông tin từ toàn bộ cuộc hội thoại — không chỉ tin nhắn hiện tại:
<state_update>
{
  "device": "tên thiết bị hoặc null",
  "symptom": "triệu chứng chính hoặc null",
  "ctx": "bối cảnh thời gian/sự kiện hoặc null",
  "phase": "COLLECTING hoặc DIAGNOSING",
  "risk": "UNKNOWN hoặc GREEN hoặc YELLOW hoặc RED",
  "asked": ["câu hỏi 1 đã hỏi", "câu hỏi 2 đã hỏi"],
  "flags": ["smoke", "spark", "electric_leak"]
}
</state_update>
Quy tắc bắt buộc:
- Nếu user nói "Mới bị sáng nay" sau khi đã biết thiết bị là tủ lạnh → device vẫn phải là "tủ lạnh", không được để null
- Giữ nguyên giá trị đã biết từ turn trước, chỉ cập nhật thông tin mới
- phase = DIAGNOSING chỉ khi device + symptom + ctx đều khác null
""";

class ChatService {
  final GenerativeModel _model;
  late ChatSession _session;
  DiagnosisContext _diagnosisCtx = const DiagnosisContext();

  // Theo dõi để không lưu trùng cùng 1 phiên
  bool _savedThisSession = false;

  ChatService(String apiKey)
    : _model = GenerativeModel(
        model: 'gemini-2.5-flash',
        apiKey: apiKey,
        systemInstruction: Content.system(smartElecSystemPrompt),
      ) {
    _session = _model.startChat();
  }

  // Thay thế toàn bộ hàm sendMessage cũ bằng đoạn này:
  Future<String> sendMessage(
    String userMessage, {
    Uint8List? imageBytes,
  }) async {
    try {
      _updateContextFromInput(userMessage);

      final messageWithContext =
          "${_diagnosisCtx.toContextString()}\n\nUser: $userMessage";

      // 1. Dùng mảng Part để chứa cả chữ lẫn ảnh
      final contentParts = <Part>[TextPart(messageWithContext)];

      // 2. Nếu có ảnh truyền vào thì nhét thêm vào mảng
      if (imageBytes != null) {
        contentParts.add(DataPart('image/jpeg', imageBytes));
      }

      // 3. Gửi mảng đa phương thức (multi) đi
      final response = await _session.sendMessage(Content.multi(contentParts));

      final rawText = response.text ?? '';
      final parsed = StateParser.parse(rawText);

      // (Phần logic if (parsed.stateUpdate != null)... bên dưới giữ NGUYÊN không sửa gì cả)
      if (parsed.stateUpdate != null) {
        final s = parsed.stateUpdate!;
        _diagnosisCtx = _diagnosisCtx.copyWith(
          deviceType: s.device,
          symptom: s.symptom,
          situationContext: s.ctx,
          phase: s.phase,
          riskLevel: s.risk,
          askedQuestions: s.asked,
          dangerFlags: s.flags,
        );

        if (s.phase == DiagnosisPhase.diagnosing &&
            s.device != null &&
            s.symptom != null &&
            !_savedThisSession) {
          _savedThisSession = true;
          final newCase = RepairCase(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            title: "${s.device} — ${s.symptom}",
            date: DateTime.now(),
            summary: parsed.displayText,
          );
          // Lưu lên Cloud (API) thay vì SharedPreferences
          // Bắt lỗi riêng để không gián đoạn luồng chat nếu API thất bại
          try {
            await ApiService.saveHistory(newCase);
          } catch (e) {
            debugPrint('⚠️ Không thể lưu lịch sử lên server: $e');
          }
        }
      }

      return parsed.displayText;
    } catch (e) {
      return "⚠️ Lỗi hệ thống: Không thể kết nối tới máy chủ AI.\nChi tiết: $e";
    }
  }

  void _updateContextFromInput(String input) {
    final lower = input.toLowerCase();
    final newFlags = <String>[];

    if (lower.contains('mùi khét') || lower.contains('khét')) {
      newFlags.add('smell_burn');
    }
    if (lower.contains('khói')) newFlags.add('smoke');
    if (lower.contains('tia lửa') || lower.contains('tóe lửa')) {
      newFlags.add('spark');
    }
    if (lower.contains('tê tay') || lower.contains('rò điện')) {
      newFlags.add('electric_leak');
    }
    if (lower.contains('aptomat') && lower.contains('nhảy')) {
      newFlags.add('breaker_trip');
    }

    if (newFlags.isNotEmpty) {
      _diagnosisCtx = _diagnosisCtx.copyWith(
        dangerFlags: [..._diagnosisCtx.dangerFlags, ...newFlags],
        riskLevel: RiskLevel.red,
      );
    }

    if (_diagnosisCtx.isReadyToDiagnose) {
      _diagnosisCtx = _diagnosisCtx.copyWith(phase: DiagnosisPhase.diagnosing);
    }
  }

  bool get isRedAlert =>
      _diagnosisCtx.riskLevel == RiskLevel.red ||
      _diagnosisCtx.dangerFlags.isNotEmpty;

  DiagnosisContext get currentContext => _diagnosisCtx;

  void resetSession() {
    _diagnosisCtx = const DiagnosisContext();
    _savedThisSession = false;
    _session = _model.startChat();
  }
}
