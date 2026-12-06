
import 'package:material_ui/material_ui.dart';
import 'package:projectx/screens/about_page.dart';
import 'package:projectx/screens/add_customer_page.dart';
import 'package:projectx/screens/dashboard_page.dart';
import 'package:projectx/screens/deliveries_page.dart';
import 'package:projectx/utils/app_navbar.dart';
import 'package:projectx/utils/app_theme.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int selectedIndex = 0;
  int deliveriesRefreshToken = 0;

  static const pageTitles = [
    'الرئيسية',
    'تسجيل',
    'التسليمات',
    'عن التطبيق',
  ];

  void _refreshDeliveries() {
    setState(() {
      deliveriesRefreshToken++;
    });
  }

  void _navigateTo(int index) {
    if (index < 0 || index >= pageTitles.length) return;

    setState(() {
      selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardPage(
        onNavigate: _navigateTo,
      ),

      AddCustomerPage(
        onCustomerChanged: _refreshDeliveries,
      ),

      DeliveriesPage(
        key: ValueKey(deliveriesRefreshToken),
      ),

      const AboutPage(),
    ];

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop = constraints.maxWidth >= 800;

            final content = Column(
              children: [
                AppBar(
                  automaticallyImplyLeading: false,
                  title: Text(
                    pageTitles[selectedIndex],
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  backgroundColor: AppTheme.background,
                  elevation: 0,
                ),

                Expanded(
                  child: IndexedStack(
                    index: selectedIndex,
                    children: pages,
                  ),
                ),
              ],
            );

            if (isDesktop) {
              return Row(
                children: [
                  AppNavbar(
                    selectedIndex: selectedIndex,
                    onDestinationSelected: _navigateTo,
                  ),

                  const VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: AppTheme.divider,
                  ),

                  Expanded(child: content),
                ],
              );
            }

            final bottomInset =
                MediaQuery.of(context).padding.bottom;

            return Stack(
              children: [
                Positioned.fill(child: content),

                Positioned(
                  left: 12,
                  right: 12,
                  bottom: bottomInset + 10,
                  child: AppNavbar(
                    selectedIndex: selectedIndex,
                    onDestinationSelected: _navigateTo,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
