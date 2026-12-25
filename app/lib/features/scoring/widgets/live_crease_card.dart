import 'package:flutter/material.dart';

import '../../../domain/models.dart';
import '../../../theme/crease_theme.dart';
import '../../../widgets/glass_surface.dart';

/// Broadcast-grade live crease table showing active batters (R, B, 4s, 6s, SR)
/// and current bowler figures (O, M, R, W, Eco) with crisp tabular alignment.
class LiveCreaseCard extends StatefulWidget {
  const LiveCreaseCard({
    super.key,
    required this.strikerEmpty,
    required this.nonStrikerEmpty,
    this.isLastManStanding = false,
    this.maxOversPerBowler,
    required this.striker,
    required this.nonStriker,
    required this.bowler,
    required this.needsNewBowler,
    this.isOpeningSelection = false,
    required this.onSwapStrike,
    required this.onSelectNextBatter,
    this.onSelectNonStriker,
    required this.onSelectNextBowler,
  });

  final bool strikerEmpty;
  final bool nonStrikerEmpty;
  final bool isLastManStanding;
  final int? maxOversPerBowler;
  final BatterLine striker;
  final BatterLine nonStriker;
  final BowlerLine bowler;
  final bool needsNewBowler;
  final bool isOpeningSelection;
  final VoidCallback onSwapStrike;
  final VoidCallback onSelectNextBatter;
  final VoidCallback? onSelectNonStriker;
  final VoidCallback onSelectNextBowler;

  @override
  State<LiveCreaseCard> createState() => _LiveCreaseCardState();
}

class _LiveCreaseCardState extends State<LiveCreaseCard> {
  double _swapTurns = 0;

  @override
  void didUpdateWidget(covariant LiveCreaseCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.strikerEmpty &&
        !oldWidget.strikerEmpty &&
        widget.striker.playerId == oldWidget.nonStriker.playerId &&
        widget.nonStriker.playerId == oldWidget.striker.playerId &&
        widget.striker.playerId.isNotEmpty) {
      _swapTurns += 0.5;
    }
  }

  void _handleSwap() {
    setState(() => _swapTurns += 0.5);
    widget.onSwapStrike();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final headerStyle = Theme.of(context).textTheme.labelMedium?.copyWith(
          fontSize: 11,
          color: c.inkSecondary,
          fontWeight: FontWeight.w600,
        );

    return GlassSurface(
      borderRadius: BorderRadius.circular(CreaseRadius.card),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Batters header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Batter',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: headerStyle,
                        ),
                      ),
                      if (!widget.isLastManStanding) ...[
                        const SizedBox(width: 4),
                        AnimatedRotation(
                          turns: _swapTurns,
                          duration: disableAnim
                              ? Duration.zero
                              : const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          child: Icon(
                            Icons.swap_vert_rounded,
                            size: 13,
                            color: c.inkSecondary.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                _ColHeader('R', width: 32, style: headerStyle),
                _ColHeader('B', width: 30, style: headerStyle),
                _ColHeader('4s', width: 26, style: headerStyle),
                _ColHeader('6s', width: 26, style: headerStyle),
                _ColHeader('SR', width: 44, style: headerStyle),
              ],
            ),
          ),
          const SizedBox(height: 5),
          if (widget.strikerEmpty)
            _ActionCreaseRow(
              icon: Icons.person_add_alt_1_rounded,
              label: widget.isOpeningSelection
                  ? 'Select striker'
                  : 'Select next batter',
              onTap: widget.onSelectNextBatter,
            )
          else
            _BatterTableRow(
              batter: widget.striker,
              isStriker: true,
              onTap: _handleSwap,
            ),
          const SizedBox(height: 2),
          if (widget.isLastManStanding)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: c.pitchGreenSoft,
                      borderRadius: BorderRadius.circular(CreaseRadius.badge),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.person_outline_rounded,
                          size: 13,
                          color: c.pitchGreen,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Last man stands · Batting solo',
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    color: c.pitchGreen,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else if (widget.nonStrikerEmpty)
            _ActionCreaseRow(
              icon: Icons.person_add_alt_1_rounded,
              label: widget.isOpeningSelection
                  ? 'Select non-striker'
                  : 'Select next batter',
              onTap: widget.onSelectNonStriker ?? widget.onSelectNextBatter,
            )
          else
            _BatterTableRow(
              batter: widget.nonStriker,
              isStriker: false,
              onTap: _handleSwap,
            ),
          Divider(height: 16, color: c.hairlineSubtle),
          // Bowler header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Bowler',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: headerStyle,
                  ),
                ),
                _ColHeader('O', width: 32, style: headerStyle),
                _ColHeader('M', width: 26, style: headerStyle),
                _ColHeader('R', width: 30, style: headerStyle),
                _ColHeader('W', width: 26, style: headerStyle),
                _ColHeader('Eco', width: 44, style: headerStyle),
              ],
            ),
          ),
          const SizedBox(height: 5),
          if (widget.needsNewBowler || widget.bowler.name.isEmpty)
            _ActionCreaseRow(
              icon: Icons.sports_baseball_outlined,
              label: widget.bowler.name.isEmpty
                  ? 'Select opening bowler'
                  : 'Select next bowler',
              onTap: widget.onSelectNextBowler,
            )
          else
            Semantics(
              button: true,
              label: 'Change bowler, currently ${widget.bowler.name}',
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: widget.onSelectNextBowler,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  widget.bowler.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(
                                        color: c.inkPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.swap_horiz_rounded,
                                size: 14,
                                color: c.inkSecondary,
                              ),
                              if (widget.maxOversPerBowler != null &&
                                  widget.bowler.legalBalls >=
                                      widget.maxOversPerBowler! * 6) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.wicketRedSoft,
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    'Max ${widget.maxOversPerBowler}ov',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          color: c.wicketRed,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        _NumCell(widget.bowler.oversText, width: 32),
                        _NumCell(
                          '${widget.bowler.maidens}',
                          width: 26,
                          muted: true,
                        ),
                        _NumCell('${widget.bowler.runsConceded}', width: 30),
                        _NumCell(
                          '${widget.bowler.wickets}',
                          width: 26,
                          bold: true,
                        ),
                        _NumCell(
                          widget.bowler.economy.toStringAsFixed(1),
                          width: 44,
                          muted: true,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BatterTableRow extends StatelessWidget {
  const _BatterTableRow({
    required this.batter,
    required this.isStriker,
    required this.onTap,
  });

  final BatterLine batter;
  final bool isStriker;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final animDuration =
        disableAnim ? Duration.zero : const Duration(milliseconds: 180);
    return Semantics(
      button: true,
      label:
          '${isStriker ? 'Striker' : 'Non-striker'} ${batter.name}, ${batter.runs} runs off ${batter.balls} balls. Tap to swap strike.',
      child: AnimatedContainer(
        duration: animDuration,
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: isStriker ? c.surfaceKey : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(4, 7, 6, 7),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: animDuration,
                      curve: Curves.easeOutCubic,
                      width: 3,
                      height: isStriker ? 16 : 6,
                      margin: const EdgeInsetsDirectional.only(end: 7),
                      decoration: BoxDecoration(
                        color: isStriker ? c.pitchGreen : Colors.transparent,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        batter.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: c.inkPrimary,
                              fontWeight:
                                  isStriker ? FontWeight.w700 : FontWeight.w500,
                            ),
                      ),
                    ),
                    if (isStriker) ...[
                      const SizedBox(width: 4),
                      Icon(
                        Icons.sports_cricket_rounded,
                        size: 13,
                        color: c.pitchGreen,
                      ),
                    ],
                  ],
                ),
              ),
              _NumCell('${batter.runs}', width: 32, bold: true),
              _NumCell('${batter.balls}', width: 30, muted: true),
              _NumCell('${batter.fours}', width: 26, muted: true),
              _NumCell('${batter.sixes}', width: 26, muted: true),
              _NumCell(
                batter.strikeRate.toStringAsFixed(1),
                width: 44,
                muted: true,
              ),
            ],
            ),
          ),
        ),
      ),
    ),
      ),
    );
  }
}

class _ActionCreaseRow extends StatelessWidget {
  const _ActionCreaseRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    return Material(
      color: c.pitchGreenSoft,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: c.pitchGreen.withValues(alpha: 0.3), width: 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: c.pitchGreen),
              const SizedBox(width: 6),
              Text(
                label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: c.pitchGreen,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ColHeader extends StatelessWidget {
  const _ColHeader(this.text, {required this.width, required this.style});
  final String text;
  final double width;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerEnd,
        child: Text(
          text,
          maxLines: 1,
          softWrap: false,
          textAlign: TextAlign.right,
          style: style,
        ),
      ),
    );
  }
}

class _NumCell extends StatelessWidget {
  const _NumCell(
    this.text, {
    required this.width,
    this.bold = false,
    this.muted = false,
  });

  final String text;
  final double width;
  final bool bold;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final c = context.crease;
    return SizedBox(
      width: width,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerEnd,
        child: Text(
          text,
          maxLines: 1,
          softWrap: false,
          textAlign: TextAlign.right,
          style: creaseNumeralStyle(
            fontSize: 14,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
            color: muted ? c.inkSecondary : c.inkPrimary,
          ),
        ),
      ),
    );
  }
}
