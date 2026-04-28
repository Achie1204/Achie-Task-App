import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../services/dbhelper.dart';
import '../services/sync.dart';
import '../services/api.dart';
import '../services/connectivity.dart';
import '../models/task.dart';
import 'login.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final DBHelper dbHelper = DBHelper();
  final SyncService syncService = SyncService();
  final ApiService apiService = ApiService();

  final TextEditingController titleController = TextEditingController();
  final TextEditingController descController = TextEditingController();

  String apiData = "";
  bool isConnected = true;
  bool isLoading = false;
  List<Map<String, dynamic>> tasks = [];

  @override
  void initState() {
    super.initState();
    _checkConnectivity();
    _loadTasks();

    ConnectivityService.onConnectivityChanged.listen((result) {
      setState(() {
        isConnected = result != ConnectivityResult.none;
      });
    });
  }

  Future<void> _checkConnectivity() async {
    final connected = await ConnectivityService.isConnected();
    setState(() => isConnected = connected);
  }

  Future<void> _loadTasks() async {
    final taskList = await dbHelper.getTasks();
    setState(() => tasks = taskList);
  }

  void addTask() async {
    if (titleController.text.trim().isEmpty ||
        descController.text.trim().isEmpty) {
      _showSnack("Fill all fields", Colors.red);
      return;
    }

    setState(() => isLoading = true);

    await dbHelper.insertTask(Task(
      title: titleController.text.trim(),
      description: descController.text.trim(),
    ).toMap());

    titleController.clear();
    descController.clear();

    await _loadTasks();
    setState(() => isLoading = false);

    _showSnack("Task saved locally", Colors.green);
  }

  void syncTasks() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || !isConnected) {
      _showSnack("No internet or user", Colors.red);
      return;
    }

    setState(() => isLoading = true);

    await syncService.syncTasks(user.uid);
    await _loadTasks();

    setState(() => isLoading = false);
    _showSnack("Synced to cloud", Colors.green);
  }

  void loadApiData() async {
    if (!isConnected) {
      _showSnack("No internet", Colors.red);
      return;
    }

    setState(() => isLoading = true);

    final data = await apiService.fetchWeather();

    setState(() {
      apiData = data;
      isLoading = false;
    });
  }

  void deleteTask(int id) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    await syncService.deleteTaskEverywhere(user.uid, id, null);
    await _loadTasks();

    _showSnack("Task deleted", Colors.red);
  }

  void logout() async {
    await FirebaseAuth.instance.signOut();
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
      );
    }
  }

  void _showSnack(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: color),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Dashboard"),
        actions: [
          IconButton(icon: const Icon(Icons.logout), onPressed: logout),
        ],
      ),

      body: RefreshIndicator(
        onRefresh: _loadTasks,
        child: ListView(
          children: [

            // 💖 HEADER
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFFE91E63), Color(0xFFF06292)],
                ),
                borderRadius:
                    BorderRadius.vertical(bottom: Radius.circular(24)),
              ),
              child: Row(
                children: [
                  const Text(
                    "Field Dashboard",
                    style: TextStyle(color: Colors.white, fontSize: 20),
                  ),
                  const Spacer(),
                  Icon(
                    isConnected ? Icons.wifi : Icons.wifi_off,
                    color: Colors.white,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [

                  // 🔹 ACTION BUTTONS
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: isLoading ? null : syncTasks,
                          child: const Text("Sync"),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: isLoading ? null : loadApiData,
                          child: const Text("API"),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // 📝 ADD TASK
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.pink.withOpacity(0.1),
                          blurRadius: 12,
                        )
                      ],
                    ),
                    child: Column(
                      children: [
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            "Add Task",
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(height: 10),

                        TextField(
                          controller: titleController,
                          decoration:
                              const InputDecoration(hintText: "Title"),
                        ),

                        const SizedBox(height: 10),

                        TextField(
                          controller: descController,
                          decoration:
                              const InputDecoration(hintText: "Description"),
                        ),

                        const SizedBox(height: 12),

                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: addTask,
                            child: isLoading
                                ? const CircularProgressIndicator(
                                    color: Colors.white,
                                  )
                                : const Text("Add Task"),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // 🌐 API DATA
                  if (apiData.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(apiData),
                    ),

                  const SizedBox(height: 20),

                  // 📋 TASK LIST
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      "Tasks (${tasks.length})",
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: tasks.length,
                    itemBuilder: (context, index) {
                      final task = tasks[index];

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.pink.withOpacity(0.08),
                              blurRadius: 10,
                            )
                          ],
                        ),
                        child: Row(
                          children: [

                            CircleAvatar(
                              backgroundColor: const Color(0xFFE91E63),
                              child: Text("${index + 1}"),
                            ),

                            const SizedBox(width: 12),

                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    task['title'] ?? '',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold),
                                  ),
                                  Text(
                                    task['description'] ?? '',
                                    style: const TextStyle(
                                        color: Colors.black54),
                                  ),
                                ],
                              ),
                            ),

                            // ☁️ SYNC ICON RESTORED
                            Icon(
                              (task['synced'] ?? 0) == 1
                                  ? Icons.cloud_done
                                  : Icons.cloud_off,
                              color: (task['synced'] ?? 0) == 1
                                  ? Colors.green
                                  : Colors.orange,
                              size: 20,
                            ),

                            const SizedBox(width: 8),

                            IconButton(
                              icon: const Icon(Icons.delete,
                                  color: Colors.red),
                              onPressed: () =>
                                  deleteTask(task['id']),
                            )
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
}