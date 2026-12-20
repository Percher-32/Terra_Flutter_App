import 'package:material_ui/material_ui.dart';
import 'package:nextfind/models/rating_models.dart';
import 'package:nextfind/services/rating_services.dart';
import 'package:nextfind/widgets/main_widgets.dart';
import 'dart:math';

class ReviewBlock extends StatefulWidget {
  const ReviewBlock({super.key, required this.ratingId});

  final int ratingId;

  @override
  State<ReviewBlock> createState() => _ReviewBlockState();
}

class _ReviewBlockState extends State<ReviewBlock> {
  late Future<Rating> _future;
  @override
  void initState() {
    super.initState();
    _future = RatingServices.getRatingFromId(widget.ratingId);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _future,
      builder: (BuildContext context, AsyncSnapshot<Rating> snapshot) {
        if (snapshot.hasData) {
          final rating = snapshot.data!;
          return MyText(rating.review ?? "NO REV");
        } else if (snapshot.hasError) {
          return const SizedBox();
        } else {
          return const CircularProgressIndicator();
        }
      },
    );
  }
}
