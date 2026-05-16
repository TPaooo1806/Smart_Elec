import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../services/api_service.dart';
import '../models/diagnosis_state.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:flutter/services.dart';
import '../Widgets/custom_loading_button.dart';
import '../Widgets/booking_bottom_sheet.dart';

class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final Uint8List? imageBytes;
  final Map<String, dynamic>? state;
  final int? sessionId;
  final int? logId; // ID của AiReasoningLog — dùng cho RLHF
  String? feedback; // 'LIKE', 'DISLIKE' hoặc null

  ChatMessage({
    required this.text,
    required this.isUser,
    this.imageBytes,
    this.state,
    this.sessionId,
    this.logId,
    this.feedback,
  }) : timestamp = DateTime.now();
}

class ChatScreen extends StatefulWidget {
  final String? initialDevice;
  final String? initialQuery;

  const ChatScreen({super.key, this.initialDevice, this.initialQuery});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<ChatMessage> _messages = [];
  bool _isLoading = false;
  bool _isBooking = false;
  bool _bannerDismissed = false;
  bool _isChatLocked = false;

  DiagnosisContext _diagnosisCtx = const DiagnosisContext();
  bool _isRedAlert = false;
  int? _currentSessionId; // Thêm để theo dõi phiên hiện tại

  final ImagePicker _picker = ImagePicker();
  Uint8List? _selectedImageBytes;

  final SpeechToText _speechToText = SpeechToText();
  bool _isListening = false;
  bool _speechEnabled = false;

  @override
  void initState() {
    super.initState();
    _initSpeech();

    if (widget.initialDevice != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _textController.text = "Thiết bị ${widget.initialDevice} nhà tôi đang gặp sự cố, bạn tư vấn giúp tôi nhé.";
        _handleSend();
      });
    } else if (widget.initialQuery != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _textController.text = widget.initialQuery!;
        _handleSend();
      });
    } else {
      _messages.add(
        ChatMessage(
          text:
              "Chào bạn! Mình là **SmartElec**. Thiết bị nhà bạn đang gặp sự cố gì?",
          isUser: false,
        ),
      );
    }
  }

  void _initSpeech() async {
    try {
      _speechEnabled = await _speechToText.initialize(
        onStatus: (status) {
          if (status == 'done' || status == 'notListening') {
            if (mounted) setState(() => _isListening = false);
          }
        },
        onError: (error) {
          if (mounted) setState(() => _isListening = false);
        },
      );
      if (mounted) setState(() {});
    } catch (e) {}
  }

  void _toggleListening() async {
    if (_isChatLocked) return;
    if (_isListening) {
      await _speechToText.stop();
      if (mounted) setState(() => _isListening = false);
    } else {
      FocusScope.of(context).unfocus();
      await _speechToText.listen(
        onResult: (result) {
          if (mounted)
            setState(() => _textController.text = result.recognizedWords);
        },
        localeId: 'vi_VN',
      );
      if (mounted) setState(() => _isListening = true);
    }
  }

  Future<void> _pickImage() async {
    if (_isChatLocked) return;
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
      );
      if (image != null) {
        final bytes = await image.readAsBytes();
        if (mounted) setState(() => _selectedImageBytes = bytes);
      }
    } catch (e) {}
  }

  void _updateState(Map<String, dynamic> response) {
    if (response['state'] != null) {
      final s = response['state'];
      setState(() {
        _diagnosisCtx = _diagnosisCtx.copyWith(
          deviceType: s['device'],
          symptom: s['symptom'],
          situationContext: s['ctx'],
          phase: s['phase'] == 'DIAGNOSING'
              ? DiagnosisPhase.diagnosing
              : DiagnosisPhase.collecting,
          riskLevel: _parseRisk(s['risk']),
          askedQuestions: List<String>.from(s['asked'] ?? []),
          dangerFlags: List<String>.from(s['flags'] ?? []),
        );
        _isRedAlert =
            _diagnosisCtx.riskLevel == RiskLevel.red ||
            _diagnosisCtx.dangerFlags.isNotEmpty;
        
        if (_isRedAlert) {
          _bannerDismissed = false;
          _triggerEmergencyVibration();
        }
      });
    }
  }

  void _triggerEmergencyVibration() async {
    // Rung 3 lần khẩn cấp theo yêu cầu của User
    for (int i = 0; i < 3; i++) {
      HapticFeedback.heavyImpact();
      await Future.delayed(const Duration(milliseconds: 200));
    }
  }

  RiskLevel _parseRisk(String? value) {
    switch (value) {
      case 'RED':
        return RiskLevel.red;
      case 'YELLOW':
        return RiskLevel.yellow;
      case 'GREEN':
        return RiskLevel.green;
      default:
        return RiskLevel.unknown;
    }
  }

  Color _getThemeColor() {
    switch (_diagnosisCtx.riskLevel) {
      case RiskLevel.red:
        return Colors.red;
      case RiskLevel.yellow:
        return Colors.orange;
      case RiskLevel.green:
        return Colors.green;
      default:
        return const Color(0xff0B1B4D);
    }
  }

  Color _getBgColor() {
    switch (_diagnosisCtx.riskLevel) {
      case RiskLevel.red:
        return Colors.red.shade50;
      default:
        return Colors.white; // Màn hình chat nền trắng sạch sẽ (Material 3)
    }
  }

  Future<void> _handleSend() async {
    if (_isChatLocked) return;
    final text = _textController.text.trim();
    final imageToSend = _selectedImageBytes;
    if ((text.isEmpty && imageToSend == null) || _isLoading) return;

    if (_isListening) {
      await _speechToText.stop();
      _isListening = false;
    }
    final history = _getHistoryForAi();

    setState(() {
      _messages.add(
        ChatMessage(text: text, isUser: true, imageBytes: imageToSend),
      );
      _isLoading = true;
      _selectedImageBytes = null;
    });

    _textController.clear();
    _scrollToBottom();

    try {
      String? imageBase64;
      if (imageToSend != null) imageBase64 = base64Encode(imageToSend);
      final response = await ApiService.sendChatMessage(
        text,
        imageBase64: imageBase64,
        history: history,
        sessionId: _currentSessionId, // TRUYỀN SESSION ID HIỆN TẠI
      );
      _updateState(response);
      if (mounted) {
        setState(() {
          _currentSessionId = response['sessionId']; // CẬP NHẬT ID MỚI (nếu có)
          _messages.add(
            ChatMessage(
              text: response['text'],
              isUser: false,
              state: response['state'],
              sessionId: response['sessionId'],
              logId: response['logId'] is int ? response['logId'] : null,
            ),
          );
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted)
        setState(() {
          _messages.add(ChatMessage(text: "⚠️ Lỗi: $e", isUser: false));
          _isLoading = false;
        });
    }
    _scrollToBottom();
  }

  Future<void> _handleBooking(int? sessionId) async {
    if (sessionId == null || _isBooking) return;
    
    // Hiển thị Phiếu điền thông tin (Bottom Sheet)
    showModalBottomSheet(
      context: context,
      isScrollControlled: true, // Cho phép sheet cuộn lên khi có bàn phím
      backgroundColor: Colors.transparent,
      builder: (ctx) => BookingBottomSheet(
        sessionId: sessionId,
        deviceType: _diagnosisCtx.deviceType,
        symptom: _diagnosisCtx.symptom,
        onConfirm: (bookingData) async {
          setState(() => _isBooking = true);
          try {
            await ApiService.bookTechnician(sessionId, bookingData);
            if (mounted) {
              setState(() {
                _isBooking = false;
                _isChatLocked = true;
              });
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text("✅ Đã chốt đơn! Hệ thống đang phát sóng tìm thợ quanh khu vực của bạn."),
                  backgroundColor: Colors.green,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          } catch (e) {
            if (mounted) {
              setState(() => _isBooking = false);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text("❌ Lỗi: $e"), backgroundColor: Colors.red),
              );
            }
          }
        },
      ),
    );
  }

  // ─── HHÀM XỬ LÝ LIKE/DISLIKE (RLHF) ───
  Future<void> _handleFeedback(ChatMessage msg, String type) async {
    if (msg.feedback == type) {
      // Bấm lần 2 vào cùng loại = bỏ chọn
      setState(() => msg.feedback = null);
      return;
    }
    setState(() => msg.feedback = type); // Cập nhật UI ngay lập tức

    if (msg.logId == null) return; // Chưa có logId thì không gọi API

    // Gọi API ngầm — không loading, không block UI
    ApiService.submitAiFeedback(
      logId: msg.logId!,
      feedback: type, // "LIKE" hoặc "DISLIKE"
    );
  }

  List<Map<String, String>> _getHistoryForAi() {
    final history = _messages
        .map((m) => {'role': m.isUser ? 'user' : 'model', 'content': m.text})
        .toList();
    while (history.isNotEmpty && history.first['role'] == 'model') {
      history.removeAt(0);
    }
    return history;
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _resetSession() async {
    // 1. Gọi API Reset để hủy phiên cũ trên server (nếu đang có phiên)
    if (_currentSessionId != null) {
      try {
        await ApiService.resetAiSession(_currentSessionId!);
      } catch (e) {
        debugPrint("Lỗi reset session: $e");
      }
    }

    setState(() {
      _currentSessionId = null; // Đưa về null để bắt đầu phiên mới toanh
      _diagnosisCtx = const DiagnosisContext();
      _isRedAlert = false;
      _messages.clear();
      _bannerDismissed = false;
      _isChatLocked = false;
      _isBooking = false;
      _messages.add(
        ChatMessage(
          text:
              "Đã reset phiên chẩn đoán. Bạn cần SmartElec hỗ trợ thiết bị nào?",
          isUser: false,
        ),
      );
    });
  }

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Widget _buildContextCard() {
    final ctx = _diagnosisCtx;
    if (ctx.deviceType == null && ctx.symptom == null)
      return const SizedBox.shrink();
    final themeColor = _getThemeColor();
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: themeColor.withOpacity(0.5), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(
            _isRedAlert ? Icons.warning_rounded : Icons.memory,
            color: themeColor,
            size: 28,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ctx.deviceType ?? "Đang xác định thiết bị...",
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                if (ctx.symptom != null)
                  Text(
                    ctx.symptom!,
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: themeColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              ctx.phase == DiagnosisPhase.diagnosing ? "Chẩn đoán" : "Thu thập",
              style: TextStyle(
                color: themeColor,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _getBgColor(),
      appBar: _buildAppBar(),
      body: Column(
        children: [
          // 🔔 Banners & Context Cards (Fixed at top)
          if (_isRedAlert && !_bannerDismissed) _buildRedAlertBanner(),
          _buildContextCard(),

          Expanded(
            child: RefreshIndicator(
              color: Colors.blueAccent,
              onRefresh: () async {
                _resetSession();
                await Future.delayed(const Duration(milliseconds: 500));
              },
              child: ListView(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                physics:
                    const AlwaysScrollableScrollPhysics(), // Đảm bảo luôn cuộn được để pull-to-refresh
                children: [
                  const SizedBox(height: 8),
                  if (_messages.isEmpty)
                    SizedBox(
                      height: MediaQuery.of(context).size.height * 0.5,
                      child: _buildEmptyState(),
                    )
                  else
                    ..._messages.map((m) => _buildMessageBubble(m)),
                  if (_isLoading) _buildTypingIndicator(),
                ],
              ),
            ),
          ),
          _buildMessageInput(),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    // 1. Nâng cấp AppBar (Header)
    return AppBar(
      backgroundColor: _isRedAlert 
        ? const Color.fromARGB(255, 255, 235, 235) // Đỏ nhạt khi có nguy hiểm
        : const Color.fromARGB(255, 241, 245, 249), // Màu mặc định
      elevation: 1,
      shadowColor: Colors.black.withOpacity(0.1),
      iconTheme: const IconThemeData(color: Colors.black87),
      title: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [Colors.blueAccent, Colors.blue[800]!],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: const Icon(
              Icons.electrical_services,
              size: 18,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 10),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "SmartElec",
                style: TextStyle(
                  color: Color.fromARGB(255, 214, 130, 27),
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
              Text(
                "AI Chẩn đoán thiết bị điện",
                style: TextStyle(color: Colors.black54, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh_rounded, color: Colors.black87),
          tooltip: "Reset phiên",
          onPressed: _resetSession,
        ),
      ],
    );
  }

  Widget _buildRedAlertBanner() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      decoration: BoxDecoration(
        color: Colors.red.shade800,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: Colors.white,
            size: 24,
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'CẢNH BÁO NGUY HIỂM',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                Text(
                  'Phát hiện rủi ro cao — Ngắt điện ngay lập tức!',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, color: Colors.white, size: 20),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: () => setState(() => _bannerDismissed = true),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage msg) {
    final isUser = msg.isUser;
    final isReadyToBook =
        msg.state != null && msg.state!['phase'] == 'READY_TO_BOOK';
    final themeColor = _getThemeColor();

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: isUser
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: isUser
                ? MainAxisAlignment.end
                : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!isUser) ...[
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [Colors.blueAccent, Colors.blue[800]!],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: const Icon(
                    Icons.electrical_services,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isUser ? const Color(0xFF001F4E) : Colors.grey[50],
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(18),
                      topRight: const Radius.circular(18),
                      bottomLeft: Radius.circular(isUser ? 18 : 0),
                      bottomRight: Radius.circular(isUser ? 0 : 18),
                    ),
                    border:
                        !isUser &&
                            msg.state != null &&
                            msg.state!['risk'] == 'RED'
                        ? Border.all(color: Colors.red.shade200, width: 1)
                        : null,
                    boxShadow: !isUser
                        ? [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : [],
                  ),
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.78,
                  ),
                  child: Column(
                    crossAxisAlignment: isUser
                        ? CrossAxisAlignment.end
                        : CrossAxisAlignment.start,
                    children: [
                      if (msg.imageBytes != null) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(
                            msg.imageBytes!,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        ),
                        if (msg.text.isNotEmpty) const SizedBox(height: 8),
                      ],
                      if (msg.text.isNotEmpty)
                        MarkdownBody(
                          data: msg.text,
                          styleSheet: MarkdownStyleSheet(
                            p: TextStyle(
                              color: isUser ? Colors.white : Colors.black87,
                              fontSize: 15,
                              height: 1.5,
                            ),
                            strong: TextStyle(
                              color: isUser ? Colors.white : Colors.black,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                            listBullet: TextStyle(
                              color: isUser ? Colors.white : Colors.black87,
                            ),
                            blockquoteDecoration: BoxDecoration(
                              color: Colors.orange.shade50,
                              borderRadius: BorderRadius.circular(4),
                              border: Border(
                                left: BorderSide(
                                  color: Colors.orange.shade400,
                                  width: 3,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (!isUser) const SizedBox(width: 32),
            ],
          ),
          if (!isUser)
            Padding(
              padding: const EdgeInsets.only(left: 48, top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isReadyToBook && !_isChatLocked) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        SizedBox(
                          width: 160,
                          child: CustomLoadingButton(
                            text: "Đặt thợ ngay",
                            isLoading: _isBooking,
                            onPressed: () => _handleBooking(msg.sessionId),
                            height: 45,
                            borderRadius: 12,
                            gradientColors: [Colors.green, Colors.green.shade700],
                            textStyle: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: _isBooking ? null : () {},
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: Colors.grey.shade400),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                          ),
                          child: Text(
                            "Thôi",
                            style: TextStyle(color: Colors.grey.shade600),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    children: [
                      _buildFeedbackButton(
                        Icons.thumb_up_alt_outlined,
                        Colors.green,
                        msg.feedback == 'like',
                        () => _handleFeedback(msg, 'like'),
                      ),
                      const SizedBox(width: 4),
                      _buildFeedbackButton(
                        Icons.thumb_down_alt_outlined,
                        Colors.redAccent,
                        msg.feedback == 'dislike',
                        () => _handleFeedback(msg, 'dislike'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFeedbackButton(
    IconData icon,
    Color activeColor,
    bool isActive,
    VoidCallback onTap,
  ) {
    final color = isActive ? activeColor : Colors.grey.shade400;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: isActive ? color.withOpacity(0.1) : Colors.transparent,
          border: Border.all(color: isActive ? color : color.withOpacity(0.3)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          isActive
              ? (icon == Icons.thumb_up_alt_outlined
                    ? Icons.thumb_up_alt
                    : Icons.thumb_down_alt)
              : icon,
          size: 14,
          color: color,
        ),
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Padding(
      padding: const EdgeInsets.only(left: 16, bottom: 8),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [Colors.blueAccent, Colors.blue[800]!],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: const Icon(
              Icons.electrical_services,
              size: 16,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(18),
                topRight: const Radius.circular(18),
                bottomLeft: const Radius.circular(0),
                bottomRight: const Radius.circular(18),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: const _AnimatedTypingDots(),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.electrical_services,
            size: 64,
            color: Colors.grey.shade300,
          ),
          const SizedBox(height: 16),
          Text(
            "SmartElec sẵn sàng hỗ trợ",
            style: TextStyle(
              color: Colors.grey.shade500,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            "Mô tả tình trạng thiết bị để bắt đầu",
            style: TextStyle(color: Colors.grey.shade400, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageInput() {
    // 3. Sửa lỗi Tràn viền Khung Nhập Chat (Bottom Input Bar)
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_selectedImageBytes != null)
              Stack(
                children: [
                  Container(
                    margin: const EdgeInsets.only(bottom: 10, left: 40),
                    height: 80,
                    width: 80,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      image: DecorationImage(
                        image: MemoryImage(_selectedImageBytes!),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  Positioned(
                    top: -10,
                    right: -10,
                    child: IconButton(
                      icon: const Icon(Icons.cancel, color: Colors.black54),
                      onPressed: () =>
                          setState(() => _selectedImageBytes = null),
                    ),
                  ),
                ],
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                GestureDetector(
                  onTap: _isChatLocked || !_speechEnabled
                      ? null
                      : _toggleListening,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    margin: EdgeInsets.zero,
                    decoration: BoxDecoration(
                      color: _isListening
                          ? Colors.red.shade100
                          : Colors.transparent,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _isListening ? Icons.mic : Icons.mic_none,
                      color: _isChatLocked
                          ? Colors.grey.shade300
                          : (_speechEnabled
                                ? (_isListening ? Colors.red : Colors.black87)
                                : Colors.grey.shade400),
                      size: 26,
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.image_outlined,
                    color: _isChatLocked
                        ? Colors.grey.shade300
                        : Colors.black87,
                    size: 26,
                  ),
                  onPressed: _isChatLocked || _isLoading ? null : _pickImage,
                  padding: const EdgeInsets.all(8),
                  constraints: const BoxConstraints(),
                ),
                Expanded(
                  child: TextField(
                    controller: _textController,
                    enabled: !_isChatLocked,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _handleSend(),
                    minLines: 1,
                    maxLines: 5,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.grey[200],
                      hintText: _isChatLocked
                          ? "Hệ thống đang tìm thợ..."
                          : (_speechEnabled
                                ? "Nhập mô tả hoặc chạm Mic..."
                                : "Nhập mô tả hoặc gửi ảnh..."),
                      hintStyle: TextStyle(
                        color: Colors.grey.shade500,
                        fontSize: 14,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: const BorderSide(
                          color: Colors.blueAccent,
                          width: 1.2,
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _isChatLocked || _isLoading ? null : _handleSend,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 44,
                    height: 44,
                    margin: EdgeInsets.zero,
                    decoration: BoxDecoration(
                      color: _isChatLocked || _isLoading
                          ? Colors.grey.shade300
                          : const Color(0xff0B1B4D),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _isLoading
                          ? Icons.hourglass_top_rounded
                          : Icons.send_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AnimatedTypingDots extends StatefulWidget {
  const _AnimatedTypingDots();
  @override
  State<_AnimatedTypingDots> createState() => _AnimatedTypingDotsState();
}

class _AnimatedTypingDotsState extends State<_AnimatedTypingDots>
    with TickerProviderStateMixin {
  late final List<AnimationController> _controllers;
  late final List<Animation<double>> _animations;
  @override
  void initState() {
    super.initState();
    _controllers = List.generate(
      3,
      (i) => AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 400),
      ),
    );
    _animations = _controllers
        .map(
          (c) => Tween<double>(
            begin: 0,
            end: -6,
          ).animate(CurvedAnimation(parent: c, curve: Curves.easeInOut)),
        )
        .toList();
    for (int i = 0; i < 3; i++) {
      Future.delayed(Duration(milliseconds: i * 150), () {
        if (mounted) _controllers[i].repeat(reverse: true);
      });
    }
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          "SmartElec đang phân tích",
          style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
        ),
        const SizedBox(width: 6),
        ...List.generate(
          3,
          (i) => AnimatedBuilder(
            animation: _animations[i],
            builder: (_, __) => Transform.translate(
              offset: Offset(0, _animations[i].value),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
