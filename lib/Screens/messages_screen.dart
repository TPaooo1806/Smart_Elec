import 'package:flutter/material.dart';
import 'messenger_chat_screen.dart';
import '../models/chat_message.dart';

class MessagesScreen extends StatelessWidget {
  const MessagesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // Tạo sẵn 1 người dùng mẫu (Thợ Lao) để truyền vào màn hình Chat
    final thoLao = User(id: 4, fullName: 'Lao (Thợ)', role: 'TECHNICIAN');

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          "Tin nhắn",
          style: TextStyle(
            color: Colors.black,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search, color: Colors.black),
            onPressed: () {},
          ),
        ],
      ),
      body: ListView(
        children: [
          // Dòng danh sách chat mẫu
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: CircleAvatar(
              radius: 28,
              backgroundColor: Colors.grey[300],
              child: const Icon(Icons.person, color: Colors.white, size: 30),
            ),
            title: Text(
              thoLao.fullName,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            subtitle: const Text(
              "Bạn: Cảm ơn anh nhé",
              style: TextStyle(color: Colors.grey, fontSize: 14),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Text(
              "10:45",
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
            onTap: () {
              // CHUYỂN HƯỚNG SANG TRANG MESSENGER CHAT KHI BẤM VÀO
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => MessengerChatScreen(
                    sessionId: 1, // Mã ID của phiên chat
                    receiver: thoLao, // Truyền thông tin người nhận
                  ),
                ),
              );
            },
          ),
          
          // Thêm một người khác để danh sách nhìn đầy đủ hơn
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: CircleAvatar(
              radius: 28,
              backgroundColor: Colors.grey[300],
              child: const Icon(Icons.person, color: Colors.white, size: 30),
            ),
            title: const Text(
              "Tuấn (Thợ Điện)",
              style: TextStyle(fontSize: 16),
            ),
            subtitle: const Text(
              "Đã gửi báo giá mới",
              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black87, fontSize: 14),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text("Hôm qua", style: TextStyle(color: Colors.grey, fontSize: 12)),
                SizedBox(height: 4),
                CircleAvatar(radius: 6, backgroundColor: Colors.orange), // Chấm xanh/cam báo tin chưa đọc
              ],
            ),
            onTap: () {
              // Tương tự, nếu có dữ liệu thật sẽ truyền User của Tuấn vào
            },
          ),
        ],
      ),
    );
  }
}
