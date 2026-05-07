import 'package:flutter/material.dart';

class JobDetailScreen extends StatelessWidget {
  final String jobId;

  const JobDetailScreen({Key? key, required this.jobId}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chi tiết đơn hàng mới'),
        backgroundColor: const Color(0xff0B1B4D),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.build_circle, size: 80, color: Colors.orange),
            const SizedBox(height: 20),
            Text(
              'Đơn hàng ID: #$jobId',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            const Text('Đang tải thông tin chi tiết...'),
            const SizedBox(height: 30),
            ElevatedButton(
              onPressed: () {
                // Logic nhận đơn sẽ ở đây
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 15),
              ),
              child: const Text('CHẤP NHẬN ĐƠN', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }
}
