import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:intl/intl.dart';
import '../services/chat_service.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:typed_data';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:flutter/services.dart';

class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final Uint8List? imageBytes;

  ChatMessage({required this.text, required this.isUser, this.imageBytes})
    : timestamp = DateTime.now();
}

class ChatScreen extends StatefulWidget {
  final String? initialDevice;

  const ChatScreen({super.key, this.initialDevice});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final ChatService _chatService;
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<ChatMessage> _messages = [];
  bool _isLoading = false;
  bool _bannerDismissed = false;

  // --- Biến Xử lý Ảnh ---
  final ImagePicker _picker = ImagePicker();
  Uint8List? _selectedImageBytes;

  // --- Biến Xử lý Ghi âm ---
  final SpeechToText _speechToText = SpeechToText();
  bool _isListening = false;
  bool _speechEnabled = false;

  @override
  void initState() {
    super.initState();
    _initSpeech();

    _chatService = ChatService(dotenv.env['GEMINI_API_KEY'] ?? '');

    if (widget.initialDevice != null) {
      _handleInitialDevice();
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

  // ==========================================
  // HÀM XỬ LÝ GHI ÂM (TAP)
  // ==========================================
  void _initSpeech() async {
    try {
      _speechEnabled = await _speechToText.initialize(
        onStatus: (status) {
          debugPrint('Trạng thái Mic: $status');
          if (status == 'done' || status == 'notListening') {
            if (mounted) setState(() => _isListening = false);
          }
        },
        onError: (errorNotification) {
          debugPrint('Lỗi Mic: ${errorNotification.errorMsg}');
          if (mounted) setState(() => _isListening = false);
        },
      );
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint("Lỗi khởi tạo SpeechToText: $e");
    }
  }

  void _toggleListening() async {
    if (_isListening) {
      await _speechToText.stop();
      if (mounted) setState(() => _isListening = false);
    } else {
      FocusScope.of(context).unfocus();
      await _speechToText.listen(
        onResult: (result) {
          if (mounted) {
            setState(() {
              _textController.text = result.recognizedWords;
            });
          }
        },
        localeId: 'vi_VN',
      );
      if (mounted) setState(() => _isListening = true);
    }
  }

  // ==========================================
  // HÀM XỬ LÝ ẢNH
  // ==========================================
  Future<void> _pickImage() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
      );
      if (image != null) {
        final bytes = await image.readAsBytes();
        if (mounted) {
          setState(() {
            _selectedImageBytes = bytes;
          });
        }
      }
    } catch (e) {
      debugPrint("Lỗi chọn ảnh: $e");
    }
  }

  // ==========================================
  // CÁC HÀM XỬ LÝ LOGIC CHAT
  // ==========================================
  Future<void> _handleInitialDevice() async {
    final userMsg = "Tôi cần hỗ trợ sửa **${widget.initialDevice}**";

    setState(() {
      _messages.add(ChatMessage(text: userMsg, isUser: true));
      _isLoading = true;
    });

    final response = await _chatService.sendMessage(
      "Tôi đang gặp vấn đề với ${widget.initialDevice}",
    );

    if (mounted) {
      setState(() {
        _messages.add(ChatMessage(text: response, isUser: false));
        _isLoading = false;
      });
    }
  }

  Future<void> _handleSend() async {
    final text = _textController.text.trim();
    final imageToSend = _selectedImageBytes;

    if ((text.isEmpty && imageToSend == null) || _isLoading) return;

    if (_isListening) {
      await _speechToText.stop();
      _isListening = false;
    }

    setState(() {
      _messages.add(
        ChatMessage(text: text, isUser: true, imageBytes: imageToSend),
      );
      _isLoading = true;
      _bannerDismissed = false;
      _selectedImageBytes = null;
    });

    _textController.clear();
    _scrollToBottom();

    try {
      final responseText = await _chatService.sendMessage(
        text,
        imageBytes: imageToSend,
      );

      if (mounted) {
        setState(() {
          _messages.add(ChatMessage(text: responseText, isUser: false));
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _messages.add(ChatMessage(text: "⚠️ Lỗi kết nối.", isUser: false));
          _isLoading = false;
        });
      }
    }
    _scrollToBottom();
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

  void _resetSession() {
    setState(() {
      _chatService.resetSession();
      _messages.clear();
      _bannerDismissed = false;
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

  // ==========================================
  // PHẦN GIAO DIỆN (UI) MỚI: CARD CHẨN ĐOÁN
  // ==========================================
  Widget _buildContextCard() {
    final ctx = _chatService.currentContext;
    if (ctx.deviceType == null && ctx.symptom == null) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _chatService.isRedAlert
              ? Colors.red.shade400
              : Colors.blue.shade200,
          width: 1.5,
        ),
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
            _chatService.isRedAlert ? Icons.warning_rounded : Icons.memory,
            color: _chatService.isRedAlert
                ? Colors.red
                : const Color(0xff0B1B4D),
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
              color: ctx.phase.name == 'diagnosing'
                  ? Colors.green.shade100
                  : Colors.orange.shade100,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              ctx.phase.name == 'diagnosing' ? "Chẩn đoán" : "Thu thập",
              style: TextStyle(
                color: ctx.phase.name == 'diagnosing'
                    ? Colors.green.shade800
                    : Colors.orange.shade800,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // PHẦN GIAO DIỆN (UI) CHÍNH
  // ==========================================
  @override
  Widget build(BuildContext context) {
    // Kích hoạt rung nếu phát hiện nguy hiểm
    if (_chatService.isRedAlert && !_bannerDismissed) {
      HapticFeedback.heavyImpact();
    }

    return Scaffold(
      // Đổi màu nền Scaffold nếu có nguy hiểm
      backgroundColor: _chatService.isRedAlert
          ? Colors.red.shade50
          : const Color(0xffF0F2F5),
      appBar: _buildAppBar(),
      body: Column(
        children: [
          if (_chatService.isRedAlert && !_bannerDismissed)
            _buildRedAlertBanner(),

          // HIỂN THỊ CARD CHẨN ĐOÁN
          _buildContextCard(),

          Expanded(
            child: _messages.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      return _buildMessageBubble(_messages[index]);
                    },
                  ),
          ),
          if (_isLoading) _buildTypingIndicator(),
          _buildMessageInput(),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: const Color(0xff0B1B4D),
      elevation: 0,
      iconTheme: const IconThemeData(color: Colors.white),
      title: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: Colors.white.withOpacity(0.15),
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
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                "AI Chẩn đoán thiết bị điện",
                style: TextStyle(color: Colors.white60, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh_rounded, color: Colors.white),
          tooltip: "Reset phiên",
          onPressed: _resetSession,
        ),
      ],
    );
  }

  Widget _buildRedAlertBanner() {
    return Container(
      color: Colors.red.shade800,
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isUser) ...[
            CircleAvatar(
              radius: 15,
              backgroundColor: const Color(0xff0B1B4D),
              child: const Icon(
                Icons.electrical_services,
                size: 15,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isUser ? const Color(0xff0B1B4D) : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(isUser ? 16 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 16),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.06),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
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
                          color: isUser
                              ? Colors.white
                              : const Color(0xff0B1B4D),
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
    );
  }

  Widget _buildTypingIndicator() {
    return Padding(
      padding: const EdgeInsets.only(left: 16, bottom: 8),
      child: Row(
        children: [
          CircleAvatar(
            radius: 15,
            backgroundColor: const Color(0xff0B1B4D),
            child: const Icon(
              Icons.electrical_services,
              size: 15,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 6,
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
              children: [
                GestureDetector(
                  onTap: _speechEnabled ? _toggleListening : null,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _isListening
                          ? Colors.red.shade100
                          : Colors.transparent,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _isListening ? Icons.mic : Icons.mic_none,
                      color: _speechEnabled
                          ? (_isListening
                                ? Colors.red
                                : const Color(0xff0B1B4D))
                          : Colors.grey.shade400,
                      size: 26,
                    ),
                  ),
                ),

                IconButton(
                  icon: const Icon(
                    Icons.image_outlined,
                    color: Color(0xff0B1B4D),
                    size: 26,
                  ),
                  onPressed: _isLoading ? null : _pickImage,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
                const SizedBox(width: 8),

                Expanded(
                  child: TextField(
                    controller: _textController,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _handleSend(),
                    maxLines: null,
                    decoration: InputDecoration(
                      hintText: _speechEnabled
                          ? "Nhập mô tả hoặc chạm Mic..."
                          : "Nhập mô tả hoặc gửi ảnh...",
                      hintStyle: TextStyle(
                        color: Colors.grey.shade400,
                        fontSize: 14,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: Colors.grey.shade100,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _isLoading ? null : _handleSend,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: _isLoading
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
    _controllers = List.generate(3, (i) {
      return AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 400),
      );
    });

    _animations = _controllers.map((c) {
      return Tween<double>(
        begin: 0,
        end: -6,
      ).animate(CurvedAnimation(parent: c, curve: Curves.easeInOut));
    }).toList();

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
        ...List.generate(3, (i) {
          return AnimatedBuilder(
            animation: _animations[i],
            builder: (_, __) {
              return Transform.translate(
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
              );
            },
          );
        }),
      ],
    );
  }
}
