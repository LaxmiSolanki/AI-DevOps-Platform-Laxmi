"""Read-only DevOps analysis CLI."""
import argparse
import sys
from .application_detector import detect_application
from .reporter import build_report, render_report, save_report
from .config import AnalysisConfig
from .analyzer import analyze_live


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--project-root', default='.')
    parser.add_argument('--detect-only', action='store_true')
    parser.add_argument('--ai', action='store_true', help='Opt in to sanitized Gemini analysis')
    parser.add_argument('--output', help='New JSON file; existing files are not overwritten')
    args = parser.parse_args(argv)
    if args.detect_only and args.ai:
        parser.error('--detect-only cannot be combined with --ai')
    try:
        application = detect_application(args.project_root)
        report = {'application': application} if args.detect_only else build_report(analyze_live(AnalysisConfig.from_env(), use_ai=args.ai), application)
        if args.output:
            save_report(report, args.output)
        print(render_report(report))
        return 0
    except (OSError, ValueError, RuntimeError) as exc:
        print(f'Analysis failed: {type(exc).__name__}', file=sys.stderr)
        return 1


if __name__ == '__main__':
    sys.exit(main())
