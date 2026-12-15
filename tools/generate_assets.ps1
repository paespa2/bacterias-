param(
    [string]$OutRoot = (Join-Path (Split-Path -Parent $PSScriptRoot) "assets"),
    [switch]$OnlyBacteriaSheets
)

$ErrorActionPreference = "Stop"

$dirs = @(
    (Join-Path $OutRoot "bacteria"),
    (Join-Path $OutRoot "map"),
    (Join-Path $OutRoot "effects"),
    (Join-Path $OutRoot "ui\icons")
)
foreach ($d in $dirs) {
    if (-not (Test-Path $d)) {
        New-Item -ItemType Directory -Path $d -Force | Out-Null
    }
}

$csharp = @"
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class ColoniaAssetGen
{
    private static double Hash2(int x, int y, int seed)
    {
        int n = x * 374761393 + y * 668265263 + seed * 1442695041;
        n = (n ^ (n >> 13)) * 1274126177;
        n = n ^ (n >> 16);
        return ((n & 0x7fffffff) / (double)0x7fffffff);
    }

    private static double TileNoise(double u, double v, int period, int seed)
    {
        double fx = u * period;
        double fy = v * period;
        int x0 = ((int)Math.Floor(fx)) % period;
        int y0 = ((int)Math.Floor(fy)) % period;
        if (x0 < 0) x0 += period;
        if (y0 < 0) y0 += period;
        int x1 = (x0 + 1) % period;
        int y1 = (y0 + 1) % period;
        double tx = fx - Math.Floor(fx);
        double ty = fy - Math.Floor(fy);
        double sx = tx * tx * (3.0 - 2.0 * tx);
        double sy = ty * ty * (3.0 - 2.0 * ty);

        double n00 = Hash2(x0, y0, seed);
        double n10 = Hash2(x1, y0, seed);
        double n01 = Hash2(x0, y1, seed);
        double n11 = Hash2(x1, y1, seed);
        double nx0 = n00 + (n10 - n00) * sx;
        double nx1 = n01 + (n11 - n01) * sx;
        return nx0 + (nx1 - nx0) * sy;
    }

    private static double TileFbm(double u, double v, int basePeriod, int octaves, int seed)
    {
        double sum = 0.0;
        double amp = 0.5;
        double norm = 0.0;
        int p = basePeriod;
        for (int i = 0; i < octaves; i++)
        {
            sum += amp * TileNoise(u, v, p, seed + i * 97);
            norm += amp;
            amp *= 0.5;
            p *= 2;
        }
        return sum / norm;
    }

    private static double TileWorley(double u, double v, int cells, int seed)
    {
        double fx = u * cells;
        double fy = v * cells;
        int cx = (int)Math.Floor(fx);
        int cy = (int)Math.Floor(fy);
        double minD = 9.0;
        for (int dy = -1; dy <= 1; dy++)
        {
            for (int dx = -1; dx <= 1; dx++)
            {
                int nx = ((cx + dx) % cells + cells) % cells;
                int ny = ((cy + dy) % cells + cells) % cells;
                double px = cx + dx + 0.15 + 0.7 * Hash2(nx, ny, seed);
                double py = cy + dy + 0.15 + 0.7 * Hash2(nx, ny, seed + 511);
                double ddx = px - fx;
                double ddy = py - fy;
                double d = Math.Sqrt(ddx * ddx + ddy * ddy);
                if (d < minD) minD = d;
            }
        }
        return Math.Min(1.0, minD);
    }

    private static byte ClampByte(double v)
    {
        if (v < 0) return 0;
        if (v > 255) return 255;
        return (byte)v;
    }

    private static void FillPixels(Bitmap bmp, Func<int, int, int, int, int> pixelFn)
    {
        int w = bmp.Width;
        int h = bmp.Height;
        BitmapData data = bmp.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
        int[] buf = new int[w * h];
        for (int y = 0; y < h; y++)
        {
            int row = y * w;
            for (int x = 0; x < w; x++)
            {
                buf[row + x] = pixelFn(x, y, w, h);
            }
        }
        Marshal.Copy(buf, 0, data.Scan0, buf.Length);
        bmp.UnlockBits(data);
    }

    private static int PackArgb(int a, int r, int g, int b)
    {
        return ((a & 255) << 24) | ((r & 255) << 16) | ((g & 255) << 8) | (b & 255);
    }

    private static Graphics CreateSmoothGraphics(Bitmap bmp)
    {
        Graphics g = Graphics.FromImage(bmp);
        g.SmoothingMode = SmoothingMode.AntiAlias;
        g.InterpolationMode = InterpolationMode.HighQualityBicubic;
        g.PixelOffsetMode = PixelOffsetMode.HighQuality;
        return g;
    }

    private static void DrawBacteriaFrame(Graphics g, float ox, float oy, int s, double phase, bool moving, bool withNucleoid, bool withFlagella, bool tintNeutral)
    {
        g.SetClip(new Rectangle((int)ox, (int)oy, s, s));
        float cx = ox + s * (moving ? 0.60f : 0.55f);
        float cy = oy + s * 0.50f;
        float rx = s * (moving ? 0.25f : 0.23f);
        float ry = s * (moving ? 0.19f : 0.23f);

        if (withFlagella)
        {
            float baseTailX = cx - rx * 0.90f;
            float baseTailY = cy;
            float tailLen = s * (moving ? 0.32f : 0.24f);
            double ampScale = moving ? 0.95 : 0.45;

            for (int fIdx = -1; fIdx <= 1; fIdx++)
            {
                float offY = fIdx * ry * 0.25f;
                float lenMul = fIdx == 0 ? 1.0f : 0.72f;
                PointF[] pts = new PointF[18];
                for (int i = 0; i < pts.Length; i++)
                {
                    double t = i / (double)(pts.Length - 1);
                    float px = baseTailX - (float)(t * tailLen * lenMul);
                    double wave = Math.Sin(t * 7.2 - phase + fIdx * 1.1) * (6.5 + 14.0 * t) * ampScale;
                    float py = baseTailY + offY + (float)(wave + fIdx * t * 11.0);
                    pts[i] = new PointF(px, py);
                }
                int alphaMain = fIdx == 0 ? 235 : 170;
                Color glowCol = tintNeutral ? Color.FromArgb(alphaMain / 3, 215, 215, 215) : Color.FromArgb(alphaMain / 3, 120, 245, 225);
                Color coreCol = tintNeutral ? Color.FromArgb(alphaMain, 252, 252, 252) : Color.FromArgb(alphaMain, 210, 255, 245);
                using (Pen glowPen = new Pen(glowCol, fIdx == 0 ? 9f : 5.5f))
                {
                    glowPen.StartCap = LineCap.Round;
                    glowPen.EndCap = LineCap.Round;
                    g.DrawCurve(glowPen, pts, 0.5f);
                }
                using (Pen corePen = new Pen(coreCol, fIdx == 0 ? 3.5f : 2.1f))
                {
                    corePen.StartCap = LineCap.Round;
                    corePen.EndCap = LineCap.Round;
                    g.DrawCurve(corePen, pts, 0.5f);
                }
            }
        }

        // Outer radial pili / cilia
        int piliCount = 22;
        for (int i = 0; i < piliCount; i++)
        {
            double ang = (i / (double)piliCount) * Math.PI * 2.0 + Math.Sin(phase + i * 0.7) * 0.04;
            double cosA = Math.Cos(ang);
            double sinA = Math.Sin(ang);
            float sx = cx + (float)(cosA * (rx * 0.96));
            float sy = cy + (float)(sinA * (ry * 0.96));
            float len = s * (0.045f + 0.014f * (float)Math.Sin(i * 1.9 + phase));
            double bend = 0.14 * Math.Sin(phase * 1.3 + i * 1.4);
            float mx = sx + (float)(Math.Cos(ang + bend) * (len * 0.55));
            float my = sy + (float)(Math.Sin(ang + bend) * (len * 0.55));
            float ex = sx + (float)(Math.Cos(ang - bend) * len);
            float ey = sy + (float)(Math.Sin(ang - bend) * len);
            Color pilusCol = tintNeutral ? Color.FromArgb(205, 246, 246, 246) : Color.FromArgb(195, 165, 250, 225);
            using (Pen p = new Pen(pilusCol, 2.2f))
            {
                p.EndCap = LineCap.Round;
                g.DrawCurve(p, new PointF[] { new PointF(sx, sy), new PointF(mx, my), new PointF(ex, ey) });
            }
        }

        // Glycocalyx soft aura
        using (GraphicsPath auraPath = new GraphicsPath())
        {
            auraPath.AddEllipse(cx - rx * 1.12f, cy - ry * 1.12f, rx * 2.24f, ry * 2.24f);
            using (PathGradientBrush pgb = new PathGradientBrush(auraPath))
            {
                pgb.CenterColor = tintNeutral ? Color.FromArgb(115, 242, 242, 242) : Color.FromArgb(125, 95, 240, 210);
                pgb.SurroundColors = new Color[] { Color.FromArgb(0, 0, 0, 0) };
                g.FillPath(pgb, auraPath);
            }
        }

        // Cytoplasm body (achromatic radial contrast when tintNeutral = true so all 4 colors stay vivid)
        using (GraphicsPath bodyPath = new GraphicsPath())
        {
            bodyPath.AddEllipse(cx - rx, cy - ry, rx * 2f, ry * 2f);
            using (PathGradientBrush pgb = new PathGradientBrush(bodyPath))
            {
                pgb.CenterPoint = new PointF(cx - rx * 0.10f, cy - ry * 0.10f);
                if (tintNeutral)
                {
                    pgb.CenterColor = Color.FromArgb(240, 175, 175, 175);
                    pgb.SurroundColors = new Color[] { Color.FromArgb(248, 88, 88, 88) };
                }
                else
                {
                    pgb.CenterColor = Color.FromArgb(228, 120, 245, 225);
                    pgb.SurroundColors = new Color[] { Color.FromArgb(248, 32, 138, 132) };
                }
                g.FillPath(pgb, bodyPath);
            }

            // Double cell wall membrane
            using (Pen outerMem = new Pen(tintNeutral ? Color.FromArgb(250, 255, 255, 255) : Color.FromArgb(245, 195, 255, 240), 7.0f))
            {
                g.DrawPath(outerMem, bodyPath);
            }
        }

        float irx = rx * 0.84f;
        float iry = ry * 0.84f;
        using (GraphicsPath innerWall = new GraphicsPath())
        {
            innerWall.AddEllipse(cx - irx, cy - iry, irx * 2f, iry * 2f);
            using (Pen periGap = new Pen(Color.FromArgb(175, 28, 32, 38), 4.2f))
            {
                g.DrawPath(periGap, innerWall);
            }
            using (Pen innerLine = new Pen(tintNeutral ? Color.FromArgb(230, 248, 248, 248) : Color.FromArgb(210, 140, 250, 230), 2.6f))
            {
                g.DrawPath(innerLine, innerWall);
            }
        }

        // Endoplasm dark core cavity to preserve internal contrast regardless of player tint
        if (tintNeutral)
        {
            using (GraphicsPath endo = new GraphicsPath())
            {
                endo.AddEllipse(cx - rx * 0.56f, cy - ry * 0.56f, rx * 1.12f, ry * 1.12f);
                using (PathGradientBrush egb = new PathGradientBrush(endo))
                {
                    egb.CenterColor = Color.FromArgb(195, 36, 40, 48);
                    egb.SurroundColors = new Color[] { Color.FromArgb(0, 36, 40, 48) };
                    g.FillPath(egb, endo);
                }
            }
        }

        // Ribosomes and internal granules
        Random rng = new Random(404);
        for (int gIdx = 0; gIdx < 16; gIdx++)
        {
            double ang = rng.NextDouble() * Math.PI * 2.0 + phase * 0.15;
            double rad = 0.25 + rng.NextDouble() * 0.48;
            float gx = cx + (float)(Math.Cos(ang) * rx * rad);
            float gy = cy + (float)(Math.Sin(ang) * ry * rad);
            float gs = 4f + (float)(rng.NextDouble() * 5.0);
            Color gc = tintNeutral
                ? (gIdx % 3 == 0 ? Color.FromArgb(215, 252, 252, 252) : Color.FromArgb(165, 212, 212, 212))
                : (gIdx % 3 == 0 ? Color.FromArgb(175, 245, 255, 250) : Color.FromArgb(135, 90, 220, 200));
            using (SolidBrush br = new SolidBrush(gc))
            {
                g.FillEllipse(br, gx - gs * 0.5f, gy - gs * 0.5f, gs, gs);
            }
        }

        // Coiled nucleoid
        if (withNucleoid)
        {
            float shiftX = (float)(Math.Cos(phase) * s * 0.012);
            float shiftY = (float)(Math.Sin(phase) * s * 0.012);
            DrawNucleoidAt(g, cx + shiftX, cy + shiftY, rx * 0.46f, ry * 0.46f, phase, !tintNeutral);
        }

        // Specular glassy highlight top-left
        using (GraphicsPath specPath = new GraphicsPath())
        {
            specPath.AddEllipse(cx - rx * 0.52f, cy - ry * 0.60f, rx * 0.80f, ry * 0.45f);
            using (PathGradientBrush sgb = new PathGradientBrush(specPath))
            {
                sgb.CenterColor = Color.FromArgb(105, 255, 255, 255);
                sgb.SurroundColors = new Color[] { Color.FromArgb(0, 255, 255, 255) };
                g.FillPath(sgb, specPath);
            }
        }
        g.ResetClip();
    }

    private static void DrawNucleoidAt(Graphics g, float cx, float cy, float rx, float ry, double phase, bool colored)
    {
        using (GraphicsPath glow = new GraphicsPath())
        {
            glow.AddEllipse(cx - rx * 1.2f, cy - ry * 1.2f, rx * 2.4f, ry * 2.4f);
            using (PathGradientBrush pgb = new PathGradientBrush(glow))
            {
                pgb.CenterColor = colored ? Color.FromArgb(185, 210, 175, 255) : Color.FromArgb(190, 255, 255, 255);
                pgb.SurroundColors = new Color[] { Color.FromArgb(0, 0, 0, 0) };
                g.FillPath(pgb, glow);
            }
        }

        PointF[] strand = new PointF[34];
        for (int i = 0; i < strand.Length; i++)
        {
            double t = (i / (double)(strand.Length - 1)) * Math.PI * 4.0;
            double rMod = 0.52 + 0.36 * Math.Sin(t * 1.5 + phase * 0.4);
            float px = cx + (float)(Math.Cos(t * 0.75 + 0.3) * rx * rMod);
            float py = cy + (float)(Math.Sin(t * 1.25) * ry * rMod);
            strand[i] = new PointF(px, py);
        }
        using (Pen pOut = new Pen(colored ? Color.FromArgb(185, 165, 115, 255) : Color.FromArgb(175, 210, 240, 255), 8.0f))
        {
            pOut.LineJoin = LineJoin.Round;
            g.DrawCurve(pOut, strand, 0.6f);
        }
        using (Pen pCore = new Pen(Color.FromArgb(235, 245, 250, 255), 3.6f))
        {
            pCore.LineJoin = LineJoin.Round;
            g.DrawCurve(pCore, strand, 0.6f);
        }
    }

    public static void GenerateAll(string root, bool onlyBacteriaSheets)
    {
        // 1 & 2. Player idle and move 4-frame spritesheets (2048x512)
        for (int mode = 0; mode < 2; mode++)
        {
            bool moving = (mode == 1);
            string file = System.IO.Path.Combine(root, "bacteria", moving ? "bacteria_player_move.png" : "bacteria_player_idle.png");
            using (Bitmap bmp = new Bitmap(2048, 512, PixelFormat.Format32bppArgb))
            using (Graphics g = CreateSmoothGraphics(bmp))
            {
                g.Clear(Color.Transparent);
                for (int frame = 0; frame < 4; frame++)
                {
                    double phase = (frame / 4.0) * Math.PI * 2.0;
                    DrawBacteriaFrame(g, frame * 512f, 0f, 512, phase, moving, true, true, true);
                }
                bmp.Save(file, ImageFormat.Png);
            }
        }
        if (onlyBacteriaSheets)
        {
            return;
        }

        // 3. bacteria_membrane.png (512x512 tintable neutral double-wall + pili)
        using (Bitmap bmp = new Bitmap(512, 512, PixelFormat.Format32bppArgb))
        using (Graphics g = CreateSmoothGraphics(bmp))
        {
            g.Clear(Color.Transparent);
            DrawBacteriaFrame(g, 0f, 0f, 512, 0.3, false, false, false, true);
            bmp.Save(System.IO.Path.Combine(root, "bacteria", "bacteria_membrane.png"), ImageFormat.Png);
        }

        // 4. bacteria_nucleoid.png (512x512 coiled chromatin)
        using (Bitmap bmp = new Bitmap(512, 512, PixelFormat.Format32bppArgb))
        using (Graphics g = CreateSmoothGraphics(bmp))
        {
            g.Clear(Color.Transparent);
            DrawNucleoidAt(g, 256f, 256f, 145f, 145f, 0.2, true);
            bmp.Save(System.IO.Path.Combine(root, "bacteria", "bacteria_nucleoid.png"), ImageFormat.Png);
        }

        // 5. bacteria_flagella.png (512x512 single dynamic flagellum)
        using (Bitmap bmp = new Bitmap(512, 512, PixelFormat.Format32bppArgb))
        using (Graphics g = CreateSmoothGraphics(bmp))
        {
            g.Clear(Color.Transparent);
            PointF[] pts = new PointF[28];
            for (int i = 0; i < pts.Length; i++)
            {
                double t = i / (double)(pts.Length - 1);
                float px = 450f - (float)(t * 390.0);
                float py = 256f + (float)(Math.Sin(t * 8.5) * (12.0 + 48.0 * t));
                pts[i] = new PointF(px, py);
            }
            using (Pen glow = new Pen(Color.FromArgb(110, 140, 250, 235), 18f)) { glow.StartCap = LineCap.Round; glow.EndCap = LineCap.Round; g.DrawCurve(glow, pts); }
            using (Pen core = new Pen(Color.FromArgb(240, 235, 255, 250), 7f)) { core.StartCap = LineCap.Round; core.EndCap = LineCap.Round; g.DrawCurve(core, pts); }
            bmp.Save(System.IO.Path.Combine(root, "bacteria", "bacteria_flagella.png"), ImageFormat.Png);
        }

        // 6. bacteria_damage.png (512x512 flash + membrane stress cracks)
        using (Bitmap bmp = new Bitmap(512, 512, PixelFormat.Format32bppArgb))
        using (Graphics g = CreateSmoothGraphics(bmp))
        {
            g.Clear(Color.Transparent);
            using (GraphicsPath gp = new GraphicsPath())
            {
                gp.AddEllipse(48, 48, 416, 416);
                using (PathGradientBrush pgb = new PathGradientBrush(gp))
                {
                    pgb.CenterColor = Color.FromArgb(215, 255, 245, 245);
                    pgb.SurroundColors = new Color[] { Color.FromArgb(0, 255, 90, 120) };
                    g.FillPath(pgb, gp);
                }
            }
            for (int i = 0; i < 12; i++)
            {
                double ang = (i / 12.0) * Math.PI * 2.0 + 0.15;
                float r1 = 105f, r2 = 210f;
                using (Pen p = new Pen(Color.FromArgb(230, 255, 110, 140), 4.5f))
                {
                    p.EndCap = LineCap.Round;
                    g.DrawLine(p,
                        256f + (float)(Math.Cos(ang) * r1), 256f + (float)(Math.Sin(ang) * r1),
                        256f + (float)(Math.Cos(ang + 0.12) * r2), 256f + (float)(Math.Sin(ang + 0.12) * r2));
                }
            }
            bmp.Save(System.IO.Path.Combine(root, "bacteria", "bacteria_damage.png"), ImageFormat.Png);
        }

        // 7. map/agar_base.png (512x512 tileable cellular gel)
        using (Bitmap bmp = new Bitmap(512, 512, PixelFormat.Format32bppArgb))
        {
            FillPixels(bmp, (x, y, w, h) => {
                double u = x / (double)w;
                double v = y / (double)h;
                double fbm = TileFbm(u, v, 6, 4, 101);
                double cells = TileWorley(u, v, 8, 202);
                double ridge = Math.Exp(-Math.Pow((cells - 0.55) * 4.0, 2.0));
                int r = ClampByte(11 + fbm * 13 + ridge * 7);
                int gr = ClampByte(30 + fbm * 24 + ridge * 14);
                int b = ClampByte(45 + fbm * 26 + ridge * 17);
                return PackArgb(255, r, gr, b);
            });
            bmp.Save(System.IO.Path.Combine(root, "map", "agar_base.png"), ImageFormat.Png);
        }

        // 8. map/agar_noise.png (512x512 transparent tileable cellular overlay)
        using (Bitmap bmp = new Bitmap(512, 512, PixelFormat.Format32bppArgb))
        {
            FillPixels(bmp, (x, y, w, h) => {
                double u = x / (double)w;
                double v = y / (double)h;
                double fbm = TileFbm(u, v, 8, 3, 303);
                double wor = TileWorley(u, v, 10, 404);
                double glow = Math.Max(0.0, (0.38 - wor) * 2.4) + Math.Max(0.0, (fbm - 0.58) * 1.4);
                int a = ClampByte(glow * 130.0);
                return PackArgb(a, 110, 225, 235);
            });
            bmp.Save(System.IO.Path.Combine(root, "map", "agar_noise.png"), ImageFormat.Png);
        }

        // 9. map/biofilm_texture.png (512x512 fibrous turquoise matrix)
        using (Bitmap bmp = new Bitmap(512, 512, PixelFormat.Format32bppArgb))
        {
            FillPixels(bmp, (x, y, w, h) => {
                double u = x / (double)w;
                double v = y / (double)h;
                double dx = u - 0.5, dy = v - 0.5;
                double dist = Math.Sqrt(dx * dx + dy * dy) * 2.0;
                double falloff = Math.Max(0.0, 1.0 - Math.Pow(Math.Min(1.0, dist), 2.2));
                double w1 = TileWorley(u, v, 7, 505);
                double f = TileFbm(u, v, 6, 3, 606);
                double web = Math.Max(0.0, 1.0 - Math.Abs(w1 - 0.45) * 6.5);
                int a = ClampByte(falloff * (95 + web * 125 + f * 35));
                int r = ClampByte(26 + web * 40);
                int gr = ClampByte(150 + web * 75 + f * 20);
                int b = ClampByte(145 + web * 65);
                return PackArgb(a, r, gr, b);
            });
            bmp.Save(System.IO.Path.Combine(root, "map", "biofilm_texture.png"), ImageFormat.Png);
        }

        // 10. map/toxic_texture.png (512x512 crimson/purple necrotic surface)
        using (Bitmap bmp = new Bitmap(512, 512, PixelFormat.Format32bppArgb))
        {
            FillPixels(bmp, (x, y, w, h) => {
                double u = x / (double)w;
                double v = y / (double)h;
                double dx = u - 0.5, dy = v - 0.5;
                double dist = Math.Sqrt(dx * dx + dy * dy) * 2.0;
                double falloff = Math.Max(0.0, 1.0 - Math.Pow(Math.Min(1.0, dist), 2.3));
                double wor = TileWorley(u, v, 6, 707);
                double fissure = Math.Max(0.0, 1.0 - Math.Abs(wor - 0.48) * 7.5);
                double edgeWarn = Math.Exp(-Math.Pow((dist - 0.88) * 10.0, 2.0));
                int a = ClampByte(Math.Min(1.0, falloff + edgeWarn * 0.85) * 225.0);
                int r = ClampByte(68 + fissure * 165 + edgeWarn * 175);
                int gr = ClampByte(16 + fissure * 34 + edgeWarn * 32);
                int b = ClampByte(78 + fissure * 68 + edgeWarn * 62);
                return PackArgb(a, r, gr, b);
            });
            bmp.Save(System.IO.Path.Combine(root, "map", "toxic_texture.png"), ImageFormat.Png);
        }

        // 11. map/nutrient_texture.png (512x512 glowing emerald/lime nutrient texture)
        using (Bitmap bmp = new Bitmap(512, 512, PixelFormat.Format32bppArgb))
        {
            FillPixels(bmp, (x, y, w, h) => {
                double u = x / (double)w;
                double v = y / (double)h;
                double dx = u - 0.5, dy = v - 0.5;
                double dist = Math.Sqrt(dx * dx + dy * dy) * 2.0;
                double core = Math.Exp(-dist * dist * 4.5);
                double ring = Math.Exp(-Math.Pow((dist - 0.72) * 8.0, 2.0));
                double sparkle = Math.Max(0.0, TileFbm(u, v, 8, 3, 808) - 0.45) * 1.8;
                int a = ClampByte(Math.Min(1.0, core + ring * 0.7 + sparkle * (1.0 - Math.Min(1.0, dist))) * 245.0);
                int r = ClampByte(115 * core + 85 * ring + 170 * sparkle);
                int gr = ClampByte(245 * core + 230 * ring + 245 * sparkle);
                int b = ClampByte(110 * core + 165 * ring + 140 * sparkle);
                return PackArgb(a, r, gr, b);
            });
            bmp.Save(System.IO.Path.Combine(root, "map", "nutrient_texture.png"), ImageFormat.Png);
        }

        // 12..16 Effects (512x512)
        // projectile_glow.png
        using (Bitmap bmp = new Bitmap(512, 512, PixelFormat.Format32bppArgb))
        {
            FillPixels(bmp, (x, y, w, h) => {
                double dx = (x - 256.0) / 256.0, dy = (y - 256.0) / 256.0;
                double d = Math.Sqrt(dx * dx + dy * dy);
                double core = Math.Exp(-d * d * 18.0);
                double halo = Math.Exp(-d * d * 4.2) * 0.75;
                int a = ClampByte(Math.Min(1.0, core + halo) * 255.0);
                int r = ClampByte(255 * Math.Min(1.0, core + halo * 0.95));
                int gr = ClampByte(255 * Math.Min(1.0, core + halo * 0.85));
                int b = ClampByte(255 * Math.Min(1.0, core * 0.9 + halo * 0.35));
                return PackArgb(a, r, gr, b);
            });
            bmp.Save(System.IO.Path.Combine(root, "effects", "projectile_glow.png"), ImageFormat.Png);
        }

        // impact_burst.png & collection_burst.png & energy_ring.png & cell_dissolve.png
        string[] fxNames = { "impact_burst.png", "collection_burst.png", "energy_ring.png", "cell_dissolve.png" };
        for (int idx = 0; idx < fxNames.Length; idx++)
        {
            using (Bitmap bmp = new Bitmap(512, 512, PixelFormat.Format32bppArgb))
            using (Graphics g = CreateSmoothGraphics(bmp))
            {
                g.Clear(Color.Transparent);
                if (idx == 2) // energy_ring.png
                {
                    using (Pen outer = new Pen(Color.FromArgb(140, 210, 255, 255), 24f)) { g.DrawEllipse(outer, 48, 48, 416, 416); }
                    using (Pen inner = new Pen(Color.FromArgb(245, 255, 255, 255), 10f)) { g.DrawEllipse(inner, 48, 48, 416, 416); }
                }
                else
                {
                    int rays = idx == 3 ? 16 : 12;
                    Random r = new Random(900 + idx);
                    for (int k = 0; k < rays; k++)
                    {
                        double ang = (k / (double)rays) * Math.PI * 2.0 + r.NextDouble() * 0.25;
                        float rad1 = idx == 3 ? 70f : 35f;
                        float rad2 = 175f + (float)(r.NextDouble() * 60.0);
                        Color col = idx == 1 ? Color.FromArgb(220, 155, 255, 130)
                                  : idx == 3 ? Color.FromArgb(215, 175, 245, 255)
                                  : Color.FromArgb(235, 255, 240, 165);
                        using (Pen p = new Pen(col, idx == 3 ? 8f : 10f))
                        {
                            p.EndCap = LineCap.Round;
                            g.DrawLine(p,
                                256f + (float)(Math.Cos(ang) * rad1), 256f + (float)(Math.Sin(ang) * rad1),
                                256f + (float)(Math.Cos(ang) * rad2), 256f + (float)(Math.Sin(ang) * rad2));
                        }
                        if (idx == 3)
                        {
                            float dx = 256f + (float)(Math.Cos(ang + 0.18) * (rad2 * 0.82f));
                            float dy = 256f + (float)(Math.Sin(ang + 0.18) * (rad2 * 0.82f));
                            float ds = 12f + (float)(r.NextDouble() * 14f);
                            using (SolidBrush br = new SolidBrush(col)) { g.FillEllipse(br, dx - ds * 0.5f, dy - ds * 0.5f, ds, ds); }
                        }
                    }
                    using (GraphicsPath gp = new GraphicsPath())
                    {
                        gp.AddEllipse(136, 136, 240, 240);
                        using (PathGradientBrush pgb = new PathGradientBrush(gp))
                        {
                            pgb.CenterColor = Color.FromArgb(210, 255, 255, 255);
                            pgb.SurroundColors = new Color[] { Color.FromArgb(0, 255, 255, 255) };
                            g.FillPath(pgb, gp);
                        }
                    }
                }
                bmp.Save(System.IO.Path.Combine(root, "effects", fxNames[idx]), ImageFormat.Png);
            }
        }

        // 17..20 UI Icons (256x256)
        DrawUiIcon(System.IO.Path.Combine(root, "ui", "icons", "icon_atp.png"), 0);
        DrawUiIcon(System.IO.Path.Combine(root, "ui", "icons", "icon_nutrient.png"), 1);
        DrawUiIcon(System.IO.Path.Combine(root, "ui", "icons", "icon_biofilm.png"), 2);
        DrawUiIcon(System.IO.Path.Combine(root, "ui", "icons", "icon_toxic.png"), 3);
    }

    private static void DrawUiIcon(string path, int kind)
    {
        using (Bitmap bmp = new Bitmap(256, 256, PixelFormat.Format32bppArgb))
        using (Graphics g = CreateSmoothGraphics(bmp))
        {
            g.Clear(Color.Transparent);
            Color cMain = kind == 0 ? Color.FromArgb(255, 220, 85)
                        : kind == 1 ? Color.FromArgb(125, 255, 130)
                        : kind == 2 ? Color.FromArgb(70, 225, 205)
                        : Color.FromArgb(235, 70, 135);
            using (GraphicsPath bg = new GraphicsPath())
            {
                bg.AddEllipse(20, 20, 216, 216);
                using (SolidBrush br = new SolidBrush(Color.FromArgb(45, cMain.R, cMain.G, cMain.B))) { g.FillPath(br, bg); }
                using (Pen pen = new Pen(Color.FromArgb(220, cMain.R, cMain.G, cMain.B), 10f)) { g.DrawPath(pen, bg); }
            }
            if (kind == 0) // ATP bolt
            {
                PointF[] bolt = {
                    new PointF(142, 50), new PointF(84, 132), new PointF(126, 132),
                    new PointF(110, 206), new PointF(172, 118), new PointF(130, 118)
                };
                using (SolidBrush br = new SolidBrush(cMain)) { g.FillPolygon(br, bolt); }
            }
            else if (kind == 1) // Nutrient cross + glow
            {
                using (SolidBrush br = new SolidBrush(cMain))
                {
                    g.FillRectangle(br, 108, 66, 40, 124);
                    g.FillRectangle(br, 66, 108, 124, 40);
                }
            }
            else if (kind == 2) // Biofilm spiral/waves
            {
                for (int i = 0; i < 3; i++)
                {
                    using (Pen p = new Pen(cMain, 12f))
                    {
                        p.StartCap = LineCap.Round;
                        p.EndCap = LineCap.Round;
                        g.DrawArc(p, 56 + i * 18, 56 + i * 18, 144 - i * 36, 144 - i * 36, i * 65, 220);
                    }
                }
            }
            else // Toxic biohazard lobes
            {
                for (int i = 0; i < 3; i++)
                {
                    double a = (i / 3.0) * Math.PI * 2.0 - Math.PI * 0.5;
                    float lx = 128f + (float)(Math.Cos(a) * 34f);
                    float ly = 128f + (float)(Math.Sin(a) * 34f);
                    using (Pen p = new Pen(cMain, 12f)) { g.DrawEllipse(p, lx - 28f, ly - 28f, 56f, 56f); }
                }
                using (SolidBrush br = new SolidBrush(Color.FromArgb(255, 25, 10, 35))) { g.FillEllipse(br, 110, 110, 36, 36); }
                using (Pen p = new Pen(cMain, 8f)) { g.DrawEllipse(p, 110, 110, 36, 36); }
            }
            bmp.Save(path, ImageFormat.Png);
        }
    }
}
"@

Add-Type -TypeDefinition $csharp -ReferencedAssemblies System.Drawing
[ColoniaAssetGen]::GenerateAll($OutRoot, [bool]$OnlyBacteriaSheets)
Write-Output "GENERATED_ASSETS_OK: $OutRoot (OnlyBacteriaSheets=$OnlyBacteriaSheets)"
