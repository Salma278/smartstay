import 'package:flutter/material.dart';

class AdminDashboardPage extends StatelessWidget {
  const AdminDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          Container(
            width: 200,
            color: Colors.black,
            child: const Column(
              children: [
                ListTile(
                  title: Text(
                    "Dashboard",
                    style: TextStyle(color: Colors.white),
                  ),
                ),
                ListTile(
                  title: Text("Users", style: TextStyle(color: Colors.white)),
                ),
              ],
            ),
          ),
          const Expanded(child: Center(child: Text("Admin Dashboard"))),
        ],
      ),
    );
  }
}
