class NotificationModel {
  final int id;
  final int senderId;
  final String receiverType;
  final int? receiverId;
  final String title;
  final String message;
  final bool isRead;
  final String createdAt;
  final String? senderName;

  NotificationModel({
    this.id = 0,
    this.senderId = 0,
    this.receiverType = 'all',
    this.receiverId,
    this.title = '',
    this.message = '',
    this.isRead = false,
    this.createdAt = '',
    this.senderName,
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      senderId: json['sender_id'] is int ? json['sender_id'] : int.tryParse(json['sender_id'].toString()) ?? 0,
      receiverType: json['receiver_type'] ?? 'all',
      receiverId: json['receiver_id'] is int ? json['receiver_id'] : int.tryParse(json['receiver_id'].toString()),
      title: json['title'] ?? '',
      message: json['message'] ?? '',
      isRead: json['is_read'] == 1 || json['is_read'] == true || json['is_read'] == '1',
      createdAt: json['created_at'] ?? '',
      senderName: json['sender_name'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'message': message,
      'receiver_type': receiverType,
      'receiver_id': receiverId,
    };
  }
}
