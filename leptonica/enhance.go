package leptonica

import "unsafe"

func (pix Pix) EnhancedCopy(opt EnhanceOptions) Pix {
	var enhanced Pix

	_, _, d := pix.GetDimensions()
	if d != 32 {
		enhanced = pixConvertTo8(pix, 0)
	} else {
		enhanced = pixCopy(NullPix, pix)
	}
	if enhanced == NullPix {
		return NullPix
	}

	if opt.RemoveGradient > 0 {
		tmp := pixBackgroundNorm(enhanced, NullPix, NullPix, opt.RemoveGradient, opt.RemoveGradient,
			60, opt.RemoveGradient*opt.RemoveGradient/4, opt.WhitePoint, 2, 2)
		if tmp != NullPix {
			enhanced.Destroy()
			enhanced = tmp
		}
	}

	if opt.Normalize > 0 {
		var hist Numa
		if d == 32 {
			gray := pixConvertRGBToGrayFast(enhanced)
			if gray != NullPix {
				hist = pixGetGrayHistogram(gray, 1)
				gray.Destroy()
			}
		} else {
			hist = pixGetGrayHistogram(enhanced, 1)
		}

		if hist != NullNuma {
			defer numaDestroy(&hist)

			p1, ok1 := numaHistogramGetValFromRank(hist, 0.01)
			p99, ok99 := numaHistogramGetValFromRank(hist, 0.99)

			if ok1 && ok99 && int(p99-p1) >= opt.Normalize {
				pixGammaTRC(enhanced, enhanced, 1.0, int(p1), int(p99))
			}
		}
	}

	if opt.RemoveBorders > 0 {
		// https://github.com/DanBloomberg/leptonica/issues/590
		pix2 := pixConvertTo1(enhanced, opt.RemoveBorders)
		if pix2 == NullPix {
			return enhanced
		}
		pix3 := pixRemoveBorderConnComps(pix2, 8)
		if pix3 == NullPix {
			pix2.Destroy()
			return enhanced
		}
		pixXor(pix2, pix2, pix3)
		pix3.Destroy()

		enhanced.pixSetMasked(pix2, uint(opt.WhitePoint)<<8|uint(opt.WhitePoint)<<16|uint(opt.WhitePoint)<<24)
		pix2.Destroy()
	}

	if opt.TileX > 0 {
		tmp := pixBackgroundNorm(enhanced, NullPix, NullPix, opt.TileX, opt.TileY,
			opt.Thresh, opt.MinCount, opt.WhitePoint, opt.SmoothX, opt.SmoothY)
		enhanced.Destroy()

		if tmp == NullPix {
			return NullPix
		}
		enhanced = tmp
	}

	if opt.Gamma > 0 {
		pixGammaTRC(enhanced, enhanced, float32(opt.Gamma)/100.0, opt.GammaMin, opt.GammaMax)
	}

	if opt.Contrast > 0 {
		pixContrastTRC(enhanced, enhanced, float32(opt.Contrast)/100.0)
	}

	return enhanced
}

func (pix Pix) GetGrayCopy(opt GrayOptions) Pix {
	if opt.Mode == GRAY_NONE {
		return pixCopy(NullPix, pix)
	}

	var gray Pix

	_, _, d := pix.GetDimensions()
	if d == 32 {
		if opt.MinMax == 0 {
			gray = pixConvertRGBToGrayFast(pix)
		} else {
			gray = pixConvertRGBToGrayMinMax(pix, L_CHOOSE_MAX)
		}
		if gray == NullPix {
			return NullPix
		}

		if opt.Mode != GRAY_SIMPLE {
			var mask Pix
			switch opt.Mode {
			case GRAY_CAST_KEEP_ONLY_COLORS:
				mask = pixMaskOverGrayPixels(pix, opt.WhitePoint, opt.Saturation)
			case GRAY_CAST_REMOVE_COLORS:
				mask = pixMaskOverGrayPixels(pix, opt.WhitePoint, opt.Saturation)
				if mask == NullPix {
					return gray
				}
				pixInvert(mask, mask)
			case GRAY_CAST_REMOVE_COLORS_2:
				mask = pixMaskOverColorPixels(pix, opt.ThreshDiff, opt.MinDist)
			}

			if mask == NullPix {
				return gray
			}

			gray.pixSetMasked(mask, uint(opt.WhitePoint))
			mask.Destroy()
		}
	} else if d != 8 {
		gray = pixConvertTo8(pix, 0)
	} else {
		gray = pixCopy(NullPix, pix)
	}

	if gray == NullPix {
		return NullPix
	}

	if opt.MaximizeBrightness {
		pixThresholdToValue(gray, gray, opt.WhitePoint, 255)
	}

	return gray
}

func (pix Pix) GetRawGrayData() []byte {
	gray := pix.GetGrayCopy(GrayOptions{Mode: GRAY_SIMPLE, MaximizeBrightness: false})
	if gray == NullPix {
		return nil
	}
	defer gray.Destroy()

	w, h, _ := gray.GetDimensions()
	if w == 0 || h == 0 {
		return nil
	}

	wpl := pixGetWpl(gray)
	raw := pixGetData(gray)
	if raw == nil {
		return nil
	}

	rowlen := 4 * int(wpl)
	pixels := unsafe.Slice((*byte)(unsafe.Pointer(raw)), rowlen*h)

	bytes := make([]byte, w*h)
	for i := 0; i < h; i++ {
		ofs := i * rowlen
		line := pixels[ofs : ofs+rowlen]
		for j := 0; j < w; j++ {
			val := line[j^3]
			bytes[w*i+j] = val
		}
	}

	return bytes
}
