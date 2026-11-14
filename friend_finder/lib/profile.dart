import 'package:flutter/material.dart';
import 'main.dart';

class Profile extends StatefulWidget {
  const Profile({super.key});

  @override
  State<Profile> createState() => _ProfileState();
}

class _ProfileState extends State<Profile> {
  @override
  Widget build(BuildContext context) {

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
      ),
      body: Center(
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                TextButton(
                  onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (context) =>
                                const MyHomePage(title: 'FriendFinder'),
                          ),
                        );
                      },
                  child: Text(
                    'FriendFinder',
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 50, bottom: 10, left: 10, right: 10),
              child: Column(
                children: [
                  Text(
                    'Account',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  Row(
                    children: [
                      Text(
                        'Username: ',
                      ),
                      SizedBox(
                        width: double.infinity,
                        height: 70,
                        child: Image.asset(
                          'assets/images/placeholder-image.png',
                          fit: BoxFit.cover,
                        ),
                      ),          
                    ],
                  ),
                  Padding(
              padding: const EdgeInsets.only(top: 10, left: 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child:
                  Text(
                    'Your Joined Events',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
              ),
            ),
            SizedBox(
              height: 215,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: 
                Row(
                  children: [
                    SizedBox(
                      width: 280,
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: double.infinity,
                                height: 70,
                                child: Image.asset(
                                  'assets/images/placeholder-image.png',
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Text('Shakespeare in the Park'),
                              SizedBox(height: 8),
                              Text('October 23, 5:00 PM - Rexburg'),
                              ElevatedButton(
                                onPressed: () {},
                                style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.tertiary),
                                child: const Text('Joined'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 280,
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: double.infinity,
                                height: 70,
                                child: Image.asset(
                                  'assets/images/placeholder-image.png',
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Text('Shakespeare in the Park'),
                              SizedBox(height: 8),
                              Text('October 23, 5:00 PM - Rexburg'),
                              ElevatedButton(
                                onPressed: () {},
                                style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.tertiary),
                                child: const Text('Joined'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 280,
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: double.infinity,
                                height: 70,
                                child: Image.asset(
                                  'assets/images/placeholder-image.png',
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Text('Shakespeare in the Park'),
                              SizedBox(height: 8),
                              Text('October 23, 5:00 PM - Rexburg'),
                              ElevatedButton(
                                onPressed: () {},
                                style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.tertiary),
                                child: const Text('Joined'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
              ),
            ),
          ),
        ],
      ),
    )],
  ),
),
);
}
}