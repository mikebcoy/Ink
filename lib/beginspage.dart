import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'filereadf.dart';
import 'homepage.dart';

class BeginsPage extends StatefulWidget {
  const BeginsPage({super.key});

  @override
  State<BeginsPage> createState() => _BeginsPageState(); // 注意：类名统一为_BeginsPageState（规范命名）
}

class _BeginsPageState extends State<BeginsPage> {
  // 初始化并导航到主页
  Future<void> _initializeAndNavigate() async {
    try {
      final data = await fileread(); // 等待文件读取并获取数据
      await Future.delayed(const Duration(seconds: 1)); // 额外等待1秒

      if (!mounted) return; // 检查widget是否仍然mounted

      // 在导航前恢复默认系统UI设置
      SystemChrome.setSystemUIOverlayStyle(
        const SystemUiOverlayStyle(
          statusBarColor: null, // 恢复默认状态栏颜色
          statusBarIconBrightness: Brightness.dark,
          systemNavigationBarColor: null, // 恢复导航栏默认颜色
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
      );
      SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: [SystemUiOverlay.top, SystemUiOverlay.bottom],
      );

      // 导航到主页，替换当前路由，并传入读取到的数据
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => HomePage(initialData: data)),
      );
    } catch (e) {
      // 处理错误情况
      debugPrint('初始化失败: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    // 启动初始化流程
    _initializeAndNavigate();

    // 设置状态栏透明并设置图标为白色
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light, // 状态栏图标改为白色
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light, // 导航栏图标也改为白色
      ),
    );
    // 使用 edgeToEdge 模式允许内容延伸到系统UI区域
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  @override
  void dispose() {
    // dispose 中不需要恢复设置，因为已经在导航前恢复了
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white, // 页面背景色
      extendBody: true, // 让内容扩展到底部导航栏区域
      extendBodyBehindAppBar: true, // 让body内容延伸到AppBar区域
      body: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            children: [
              // 可以添加一个全屏背景（可选，用于验证是否覆盖状态栏）
              Positioned.fill(
                child: Container(color: Colors.white), // 与Scaffold背景一致，确保无黑色
              ),
              // 图片定位
              Positioned(
                top: constraints.maxHeight * 3 / 7,
                left: 0,
                right: 0,
                child: Center(
                  child: Image(
                    image: const AssetImage('assets/images/logo.png'),
                    width: constraints.maxWidth * 2 / 7,
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      return const Text('Ink your life.');
                    },
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
