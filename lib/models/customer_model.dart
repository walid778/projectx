
class Customer {
  final int? id;
  final String chassisNumber;
  final String engineNumber;
  final String name;
  final String phone;
  final String address;
  final bool isDelivered;
  final String? deliveryDate;
  final String createdAt;

  const Customer({
    this.id,
    required this.chassisNumber,
    required this.engineNumber,
    required this.name,
    required this.phone,
    required this.address,
    this.isDelivered = false,
    this.deliveryDate,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'chassisNumber': chassisNumber,
      'engineNumber': engineNumber,
      'name': name,
      'phone': phone,
      'address': address,
      'isDelivered': isDelivered ? 1 : 0,
      'deliveryDate': deliveryDate,
      'createdAt': createdAt,
    };
  }

  factory Customer.fromMap(Map<String, dynamic> map) {
    return Customer(
      id: map['id'] as int?,
      chassisNumber: map['chassisNumber'] as String,
      engineNumber: map['engineNumber'] as String,
      name: map['name'] as String,
      phone: map['phone'] as String,
      address: map['address']?.toString() ?? '',
      isDelivered: map['isDelivered'] == 1,
      deliveryDate: map['deliveryDate'] as String?,
      createdAt: map['createdAt'] as String,
    );
  }
}
