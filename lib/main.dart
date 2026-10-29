
import 'package:flutter/material.dart';
import 'auth_service.dart';
import 'test_page.dart';


import 'core/api_client.dart';
import 'core/token_storage.dart';
import 'core/api_config.dart';
import 'features/home/home_screen.dart';


final GlobalKey<NavigatorState> navigatorKey =
GlobalKey<NavigatorState>();

Future<void> logout() async {
  debugPrint('LOGOUT: function called');

  await TokenStorage.clear();

  navigatorKey.currentState?.pushAndRemoveUntil(
    MaterialPageRoute(
      builder: (_) => const AuthScreen(),
    ),
        (_) => false,
  );
}

void main() {
  ApiClient.instance.onUnauthorized = logout;
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'My App',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF5F7FB),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF5B5FEF),
        ),
      ),
      home: const AuthScreen(),
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool isLogin = true;
  bool hidePassword = true;
  bool hideConfirmPassword = true;

  final nameController = TextEditingController();
  final usernameController  = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  @override
  void dispose() {
    nameController.dispose();
    usernameController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  void switchMode(bool login) {
    setState(() {
      isLogin = login;
      hidePassword = true;
      hideConfirmPassword = true;
    });
  }


  Future<void> submitForm() async {
    final username = usernameController.text.trim();
    final password = passwordController.text;

    if (username.isEmpty || password.isEmpty) {
      showMessage('Vui lòng nhập tên tài khoản và mật khẩu');
      return;
    }

    if (!isLogin && nameController.text.trim().isEmpty) {
      showMessage('Vui lòng nhập họ và tên');
      return;
    }

    if (!isLogin && password != confirmPasswordController.text) {
      showMessage('Mật khẩu xác nhận không khớp');
      return;
    }

    try {
      final result = await AuthService.send(
        action: isLogin ? 'login' : 'register',
        username: username,
        password: password,
        fullName: isLogin ? null : nameController.text.trim(),
      );
      debugPrint('LOGIN API RESULT: $result');

      if (!mounted) return;


      if (isLogin) {
        final token = result['token'];

        if (token == null || token.toString().isEmpty) {
          showMessage('API chưa trả về token');
          return;
        }

        await TokenStorage.save(token.toString());
        debugPrint('LOGIN: token saved');
        if (!mounted) return;

        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => HomeScreen(onLogout: logout),
          ),
        );
      } else {
        showMessage('Đăng ký thành công! Hãy đăng nhập.');
        switchMode(true);
      }

    } catch (e) {
      if (!mounted) return;

      showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }


  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 28,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo
                  Center(
                    child: Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFF777BFF),
                            Color(0xFF5155E8),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF5B5FEF)
                                .withValues(alpha: 0.25),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.lock_person_rounded,
                        color: Colors.white,
                        size: 38,
                      ),
                    ),
                  ),

                  const SizedBox(height: 26),

                  Text(
                    isLogin ? 'Chào mừng trở lại!' : 'Tạo tài khoản',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF20233A),
                    ),
                  ),

                  const SizedBox(height: 10),

                  Text(
                    isLogin
                        ? 'Đăng nhập để tiếp tục sử dụng ứng dụng'
                        : 'Điền thông tin để bắt đầu sử dụng ứng dụng',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF777B91),
                    ),
                  ),

                  const SizedBox(height: 30),

                  // Card form
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: const Color(0xFFEDEEF5),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.035),
                          blurRadius: 30,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Tabs
                        Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3F4FA),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              _buildTab('Đăng nhập', true),
                              _buildTab('Đăng ký', false),
                            ],
                          ),
                        ),

                        const SizedBox(height: 26),

                        if (!isLogin) ...[
                          _buildLabel('Họ và tên'),
                          const SizedBox(height: 8),
                          _buildInput(
                            controller: nameController,
                            hint: 'Nguyễn Văn A',
                            icon: Icons.person_outline_rounded,
                          ),
                          const SizedBox(height: 18),
                        ],

                        _buildLabel('Tên tài khoản'),
                        const SizedBox(height: 8),
                        _buildInput(
                          controller: usernameController,
                          hint: 'Nhập tên tài khoản',
                          icon: Icons.person_outline_rounded,
                        ),

                        const SizedBox(height: 18),

                        _buildLabel('Mật khẩu'),
                        const SizedBox(height: 8),
                        _buildInput(
                          controller: passwordController,
                          hint: 'Nhập mật khẩu',
                          icon: Icons.lock_outline_rounded,
                          obscureText: hidePassword,
                          suffix: IconButton(
                            onPressed: () {
                              setState(() {
                                hidePassword = !hidePassword;
                              });
                            },
                            icon: Icon(
                              hidePassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                              color: const Color(0xFF8589A0),
                            ),
                          ),
                        ),

                        if (isLogin)
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () {
                                showMessage(
                                  'Chức năng quên mật khẩu chưa được kết nối',
                                );
                              },
                              child: const Text(
                                'Quên mật khẩu?',
                                style: TextStyle(
                                  color: Color(0xFF5B5FEF),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          )
                        else ...[
                          const SizedBox(height: 18),
                          _buildLabel('Xác nhận mật khẩu'),
                          const SizedBox(height: 8),
                          _buildInput(
                            controller: confirmPasswordController,
                            hint: 'Nhập lại mật khẩu',
                            icon: Icons.lock_reset_rounded,
                            obscureText: hideConfirmPassword,
                            suffix: IconButton(
                              onPressed: () {
                                setState(() {
                                  hideConfirmPassword =
                                  !hideConfirmPassword;
                                });
                              },
                              icon: Icon(
                                hideConfirmPassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                color: const Color(0xFF8589A0),
                              ),
                            ),
                          ),
                        ],

                        const SizedBox(height: 18),

                        SizedBox(
                          height: 54,
                          child: ElevatedButton(
                            onPressed: submitForm,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF5B5FEF),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  isLogin ? 'Đăng nhập' : 'Tạo tài khoản',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  size: 20,
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 22),

                        Row(
                          children: [
                            const Expanded(child: Divider()),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: Text(
                                'HOẶC',
                                style: TextStyle(
                                  color: Colors.grey.shade500,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                            const Expanded(child: Divider()),
                          ],
                        ),

                        const SizedBox(height: 18),

                        OutlinedButton.icon(
                          onPressed: () {
                            showMessage(
                              'Đăng nhập Google chưa được cấu hình',
                            );
                          },
                          icon: const Icon(
                            Icons.g_mobiledata_rounded,
                            size: 30,
                            color: Color(0xFF4285F4),
                          ),
                          label: const Text(
                            'Tiếp tục với Google',
                            style: TextStyle(
                              color: Color(0xFF303248),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(50),
                            side: const BorderSide(
                              color: Color(0xFFE5E7EF),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        isLogin
                            ? 'Chưa có tài khoản? '
                            : 'Đã có tài khoản? ',
                        style: const TextStyle(
                          color: Color(0xFF777B91),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => switchMode(!isLogin),
                        child: Text(
                          isLogin ? 'Đăng ký ngay' : 'Đăng nhập',
                          style: const TextStyle(
                            color: Color(0xFF5B5FEF),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  const Text(
                    'Bằng việc tiếp tục, bạn đồng ý với Điều khoản '
                        'sử dụng và Chính sách bảo mật.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF9699AA),
                      fontSize: 11,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTab(String title, bool loginTab) {
    final selected = isLogin == loginTab;

    return Expanded(
      child: GestureDetector(
        onTap: () => switchMode(loginTab),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            boxShadow: selected
                ? [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 8,
              ),
            ]
                : [],
          ),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected
                  ? const Color(0xFF5B5FEF)
                  : const Color(0xFF8589A0),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        color: Color(0xFF303248),
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _buildInput({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool obscureText = false,
    TextInputType? keyboardType,
    Widget? suffix,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscureText,
      keyboardType: keyboardType,
      style: const TextStyle(
        fontSize: 14,
        color: Color(0xFF303248),
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(
          color: Color(0xFFB0B3C3),
          fontSize: 13,
        ),
        prefixIcon: Icon(
          icon,
          color: const Color(0xFF8589A0),
          size: 21,
        ),
        suffixIcon: suffix,
        filled: true,
        fillColor: const Color(0xFFFAFAFD),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: Color(0xFFE8EAF2),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: Color(0xFFE8EAF2),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(
            color: Color(0xFF5B5FEF),
            width: 1.5,
          ),
        ),
      ),
    );
  }
}
