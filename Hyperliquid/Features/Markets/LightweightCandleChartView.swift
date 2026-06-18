//
//  LightweightCandleChartView.swift
//  Hyperliquid
//
//  Interactive candlestick chart backed by TradingView Lightweight Charts.
//  The chart receives Hyperliquid candle data from Swift and renders in WKWebView
//  with pan, pinch zoom, kinetic scroll, crosshair, right price scale, and volume.
//

import SwiftUI
import WebKit

struct LightweightCandleChartView: UIViewRepresentable {
    let candles: [Candle]
    let coin: String
    let interval: CandleInterval

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.isOpaque = false
        webView.backgroundColor = UIColor(HLColor.background)
        webView.scrollView.backgroundColor = UIColor(HLColor.background)
        webView.scrollView.isScrollEnabled = true
        webView.scrollView.bounces = false
        webView.scrollView.showsVerticalScrollIndicator = false
        webView.scrollView.showsHorizontalScrollIndicator = false
        webView.scrollView.minimumZoomScale = 1
        webView.scrollView.maximumZoomScale = 1
        webView.allowsBackForwardNavigationGestures = false
        webView.navigationDelegate = context.coordinator
        context.coordinator.webView = webView
        let pinch = UIPinchGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handlePinch(_:))
        )
        pinch.delegate = context.coordinator
        webView.addGestureRecognizer(pinch)
        webView.loadHTMLString(Self.html, baseURL: URL(string: "https://cdn.jsdelivr.net"))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.pendingPayload = payloadJSONString
        context.coordinator.renderIfReady()
    }

    private var payloadJSONString: String {
        let bars = candles.map { candle in
            ChartBar(
                time: candle.startTime / 1_000,
                open: candle.open,
                high: candle.high,
                low: candle.low,
                close: candle.close,
                volume: candle.volume
            )
        }
        let payload = ChartPayload(
            coin: coin,
            interval: interval.rawValue,
            candles: bars
        )

        let encoder = JSONEncoder()
        guard let data = try? encoder.encode(payload),
              let json = String(data: data, encoding: .utf8)
        else { return #"{"coin":"","interval":"","candles":[]}"# }
        return json
    }
}

extension LightweightCandleChartView {
    final class Coordinator: NSObject, WKNavigationDelegate, UIGestureRecognizerDelegate {
        weak var webView: WKWebView?
        var pendingPayload: String?
        var isReady = false

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            isReady = true
            renderIfReady()
        }

        func renderIfReady() {
            guard isReady, let pendingPayload, let webView else { return }
            let script = "window.renderHLChart(\(pendingPayload));"
            webView.evaluateJavaScript(script)
        }

        @objc func handlePinch(_ recognizer: UIPinchGestureRecognizer) {
            guard recognizer.state == .changed, isReady, let webView else { return }
            let scale = max(0.75, min(1.35, recognizer.scale))
            recognizer.scale = 1
            webView.evaluateJavaScript("window.hlPinchZoom(\(scale));")
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }
    }

    private struct ChartPayload: Encodable {
        let coin: String
        let interval: String
        let candles: [ChartBar]
    }

    private struct ChartBar: Encodable {
        let time: Int64
        let open: Double
        let high: Double
        let low: Double
        let close: Double
        let volume: Double
    }

    private static let html = """
    <!doctype html>
    <html>
    <head>
      <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no">
      <style>
        html, body, #chart {
          margin: 0;
          width: 100%;
          height: 100%;
          overflow: hidden;
          background: #03110e;
          color: #d8ebe7;
          font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", sans-serif;
          touch-action: none;
          -webkit-user-select: none;
          user-select: none;
        }
        #fallback {
          display: none;
          align-items: center;
          justify-content: center;
          height: 100%;
          padding: 18px;
          color: #8ea4a0;
          text-align: center;
          font-size: 13px;
          line-height: 1.35;
        }
      </style>
      <script src="https://cdn.jsdelivr.net/npm/lightweight-charts@4.2.3/dist/lightweight-charts.standalone.production.js"></script>
    </head>
    <body>
      <div id="chart"></div>
      <div id="fallback">Chart library failed to load. Check network and reload this market.</div>
      <script>
        let chart;
        let candleSeries;
        let volumeSeries;
        const chartState = { key: '', userInteracted: false, barsLength: 0 };

        function formatPrice(price) {
          if (price >= 1000) return price.toFixed(1);
          if (price >= 1) return price.toFixed(4);
          return price.toPrecision(5);
        }

        function ensureChart() {
          if (!window.LightweightCharts) {
            document.getElementById('fallback').style.display = 'flex';
            return false;
          }
          if (chart) return true;

          chart = LightweightCharts.createChart(document.getElementById('chart'), {
            layout: {
              background: { type: 'solid', color: '#03110e' },
              textColor: '#8ea4a0',
              fontFamily: '-apple-system, BlinkMacSystemFont, SF Pro Display'
            },
            grid: {
              vertLines: { color: 'rgba(30, 58, 52, 0.25)' },
              horzLines: { color: 'rgba(30, 58, 52, 0.65)' }
            },
            crosshair: {
              mode: LightweightCharts.CrosshairMode.Normal,
              vertLine: { color: 'rgba(151, 252, 228, 0.35)' },
              horzLine: { color: 'rgba(151, 252, 228, 0.35)' }
            },
            rightPriceScale: {
              borderColor: 'rgba(30, 58, 52, 0.9)',
              scaleMargins: { top: 0.08, bottom: 0.28 }
            },
            timeScale: {
              borderColor: 'rgba(30, 58, 52, 0.9)',
              timeVisible: true,
              secondsVisible: false,
              rightOffset: 8,
              barSpacing: 8,
              minBarSpacing: 3
            },
            handleScroll: {
              mouseWheel: true,
              pressedMouseMove: true,
              horzTouchDrag: true,
              vertTouchDrag: false
            },
            handleScale: {
              axisPressedMouseMove: true,
              mouseWheel: true,
              pinch: true
            }
          });

          chart.timeScale().subscribeVisibleLogicalRangeChange(() => {
            chartState.userInteracted = true;
          });

          candleSeries = chart.addCandlestickSeries({
            upColor: '#1fd6a3',
            downColor: '#ff4f6d',
            borderUpColor: '#1fd6a3',
            borderDownColor: '#ff4f6d',
            wickUpColor: '#1fd6a3',
            wickDownColor: '#ff4f6d',
            priceFormat: {
              type: 'custom',
              formatter: formatPrice
            }
          });

          volumeSeries = chart.addHistogramSeries({
            priceFormat: { type: 'volume' },
            priceScaleId: '',
            scaleMargins: { top: 0.76, bottom: 0 }
          });

          new ResizeObserver(entries => {
            const rect = entries[0].contentRect;
            chart.applyOptions({ width: rect.width, height: rect.height });
          }).observe(document.getElementById('chart'));

          return true;
        }

        window.renderHLChart = function(payload) {
          if (!ensureChart()) return;
          const bars = payload.candles || [];
          const key = `${payload.coin}:${payload.interval}`;
          const shouldFit = chartState.key !== key || !chartState.userInteracted;
          chartState.key = key;
          chartState.barsLength = bars.length;
          candleSeries.setData(bars.map(bar => ({
            time: bar.time,
            open: bar.open,
            high: bar.high,
            low: bar.low,
            close: bar.close
          })));
          volumeSeries.setData(bars.map(bar => ({
            time: bar.time,
            value: bar.volume,
            color: bar.close >= bar.open ? 'rgba(31, 214, 163, 0.42)' : 'rgba(255, 79, 109, 0.48)'
          })));
          if (bars.length > 0 && shouldFit) {
            chartState.userInteracted = false;
            chart.timeScale().fitContent();
            chart.timeScale().scrollToPosition(4, false);
          }
        };

        window.hlPinchZoom = function(scale) {
          if (!chart || !Number.isFinite(scale) || scale <= 0) return;
          const range = chart.timeScale().getVisibleLogicalRange();
          if (!range) return;
          const center = (range.from + range.to) / 2;
          const currentWidth = Math.max(4, range.to - range.from);
          const maxWidth = Math.max(20, chartState.barsLength * 1.5);
          const nextWidth = Math.min(maxWidth, Math.max(8, currentWidth / scale));
          chartState.userInteracted = true;
          chart.timeScale().setVisibleLogicalRange({
            from: center - nextWidth / 2,
            to: center + nextWidth / 2
          });
        };
      </script>
    </body>
    </html>
    """
}
