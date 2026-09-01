#include <algorithm>
#include <iomanip>
#include <iostream>
#include <opencv2/imgcodecs.hpp>
#include <opencv2/imgproc.hpp>

static double clamp01(double x) {
    if (x < 0.0) {
        return 0.0;
    }
    if (x > 1.0) {
        return 1.0;
    }
    return x;
}

static double mean_brightness_01(const cv::Mat& region) {
    if (region.empty()) {
        return 0.0;
    }
    return clamp01(cv::mean(region)[0] / 255.0);
}

int main(int argc, char** argv) {
    if (argc < 2) {
        std::cerr << "usage: visual_features <image_path>\n";
        return 1;
    }

    cv::Mat img = cv::imread(argv[1], cv::IMREAD_COLOR);
    if (img.empty()) {
        std::cerr << "failed to read image\n";
        return 2;
    }

    cv::Mat gray;
    cv::cvtColor(img, gray, cv::COLOR_BGR2GRAY);

    const int h = gray.rows;
    const int w = gray.cols;
    const int hw = std::max(1, w / 2);
    const int hh = std::max(1, h / 2);

    cv::Mat q1 = gray(cv::Rect(0, 0, hw, hh));
    cv::Mat q2 = gray(cv::Rect(hw, 0, w - hw, hh));
    cv::Mat q3 = gray(cv::Rect(0, hh, hw, h - hh));
    cv::Mat q4 = gray(cv::Rect(hw, hh, w - hw, h - hh));

    cv::Scalar mean_scalar;
    cv::Scalar stddev_scalar;
    cv::meanStdDev(gray, mean_scalar, stddev_scalar);
    const double contrast = stddev_scalar[0] / 64.0;

    cv::Mat edges;
    cv::Canny(gray, edges, 100, 200);
    const double edge_density =
        static_cast<double>(cv::countNonZero(edges)) / static_cast<double>(h * w);

    const double bq1 = mean_brightness_01(q1);
    const double bq2 = mean_brightness_01(q2);
    const double bq3 = mean_brightness_01(q3);
    const double bq4 = mean_brightness_01(q4);

    // Saturation: mean of HSV S channel, same as the Python path.
    cv::Mat hsv;
    cv::cvtColor(img, hsv, cv::COLOR_BGR2HSV);
    const cv::Scalar hsv_mean = cv::mean(hsv);
    const double saturation = clamp01(hsv_mean[1] / 255.0);

    // Color warmth: (R - B + 1) / 2 on channel means (img is BGR).
    const cv::Scalar bgr_mean = cv::mean(img);
    const double r_mean = bgr_mean[2] / 255.0;
    const double b_mean = bgr_mean[0] / 255.0;
    const double color_warmth = clamp01((r_mean - b_mean + 1.0) * 0.5);

    const double c = clamp01(contrast);
    const double e = clamp01(edge_density);

    std::cout << std::fixed << std::setprecision(6);
    std::cout << "{\"contrast\":" << c << ",\"edge_density\":" << e
              << ",\"bright_q1\":" << bq1 << ",\"bright_q2\":" << bq2
              << ",\"bright_q3\":" << bq3 << ",\"bright_q4\":" << bq4
              << ",\"saturation\":" << saturation
              << ",\"color_warmth\":" << color_warmth << "}\n";
    return 0;
}
