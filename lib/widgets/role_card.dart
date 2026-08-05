import 'package:flutter/material.dart';

class RoleCard extends StatelessWidget {
  final String role;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String description;

  const RoleCard({
    super.key,
    required this.role,
    required this.icon,
    required this.color,
    required this.onTap,
    this.description = '',
  });

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final isLandscape = mediaQuery.orientation == Orientation.landscape;

    final double verticalPadding = isLandscape ? 16.0 : 32.0;
    final double horizontalPadding = isLandscape ? 12.0 : 24.0;
    final double iconBoxSize = isLandscape ? 56.0 : 72.0;
    final double iconSize = isLandscape ? 28.0 : 36.0;
    final double spacing = isLandscape ? 8.0 : 16.0;

    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: EdgeInsets.symmetric(vertical: verticalPadding, horizontal: horizontalPadding),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withOpacity(0.3), width: 1.5),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: iconBoxSize,
                height: iconBoxSize,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(icon, color: color, size: iconSize),
              ),
              SizedBox(height: spacing),
              Text(
                role,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
              ),
              if (description.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  description,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.grey[600],
                      ),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
