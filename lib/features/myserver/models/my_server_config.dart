// lib/features/myserver/models/my_server_config.dart

class MyServerConfig {
  final bool isEnabled;
  final int port;
  final String password;

  const MyServerConfig({
    this.isEnabled = false,
    this.port = 8080,
    this.password = '',
  });

  MyServerConfig copyWith({
    bool? isEnabled,
    int? port,
    String? password,
  }) {
    return MyServerConfig(
      isEnabled: isEnabled ?? this.isEnabled,
      port: port ?? this.port,
      password: password ?? this.password,
    );
  }
}
