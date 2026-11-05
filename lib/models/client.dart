class Client {
  Client({
    required this.id,
    required this.name,
    required this.phone,
    this.email = '',
    this.cpf = '',
    this.address = '',
  });

  final String id;
  String name;
  String phone;
  String email;
  String cpf;
  String address;
}
