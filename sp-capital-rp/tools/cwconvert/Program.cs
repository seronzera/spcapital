// cwconvert — gera e confere modelos/texturas do GTA V a partir de XML (formato CodeWalker).
// Uso:
//   ydr  <entrada.ydr.xml> <pasta_dds> <saida.ydr>
//   ytd  <entrada.ytd.xml> <pasta_dds> <saida.ytd>
//   info <arquivo.ydr|arquivo.ytd>        (recarrega o binário e mostra o conteúdo)
// Opção --gen9 (em qualquer posição): grava/lê no formato Enhanced (Gen9: ydr versão 159, ytd versão 5).
//   Sem ela, o formato é o Legacy (Gen8: ydr 165, ytd 13). O CodeWalker converte os shaders e texturas (EnsureGen9).
using System;
using System.IO;
using System.Linq;
using CodeWalker.GameFiles;

static class Program
{
    static int Main(string[] argv)
    {
        var args = argv.Where(a => a != "--gen9").ToArray();
        RpfManager.IsGen9 = argv.Contains("--gen9");
        try
        {
            switch (args.FirstOrDefault())
            {
                case "ydr":
                {
                    var ydr = XmlYdr.GetYdr(File.ReadAllText(args[1]), args[2]);
                    File.WriteAllBytes(args[3], ydr.Save());
                    Console.WriteLine($"ydr gravado: {args[3]} ({new FileInfo(args[3]).Length} bytes)");
                    return Info(args[3]);
                }
                case "ytd":
                {
                    var ytd = XmlYtd.GetYtd(File.ReadAllText(args[1]), args[2]);
                    File.WriteAllBytes(args[3], ytd.Save());
                    Console.WriteLine($"ytd gravado: {args[3]} ({new FileInfo(args[3]).Length} bytes)");
                    return Info(args[3]);
                }
                case "info":
                    return Info(args[1]);
                default:
                    Console.Error.WriteLine("uso: cwconvert [--gen9] ydr|ytd <xml> <pasta_dds> <saida>  |  cwconvert [--gen9] info <arquivo>");
                    return 2;
            }
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine("ERRO: " + ex);
            return 1;
        }
    }

    static int Info(string path)
    {
        var data = File.ReadAllBytes(path);
        var version = BitConverter.ToUInt32(data, 4);
        Console.WriteLine($"formato: {(RpfManager.IsGen9 ? "Gen9 (Enhanced)" : "Gen8 (Legacy)")} versão do recurso={version}");
        if (path.EndsWith(".ydr", StringComparison.OrdinalIgnoreCase))
        {
            var ydr = new YdrFile();
            ydr.Load(data);
            var d = ydr.Drawable ?? throw new Exception("Drawable não carregou");
            var models = d.DrawableModels?.High ?? Array.Empty<DrawableModel>();
            int geoms = 0, verts = 0, tris = 0;
            foreach (var m in models)
                foreach (var g in m.Geometries ?? Array.Empty<DrawableGeometry>())
                {
                    geoms++; verts += (int)g.VerticesCount; tris += (int)g.IndicesCount / 3;
                }
            var shaders = d.ShaderGroup?.Shaders?.data_items ?? Array.Empty<ShaderFX>();
            Console.WriteLine($"OK ydr: modelos={models.Length} geometrias={geoms} vertices={verts} triangulos={tris}");
            foreach (var s in shaders) Console.WriteLine($"   shader {s.Name} ({s.FileName}) parametros={s.ParametersList?.Count}");
            Console.WriteLine($"   bbox {d.BoundingBoxMin} .. {d.BoundingBoxMax}  raio={d.BoundingSphereRadius}");
            var bones = d.Skeleton?.Bones?.Items ?? Array.Empty<Bone>();
            Console.WriteLine($"   esqueleto: {bones.Length} ossos");
            foreach (var b in bones) Console.WriteLine($"   osso {b.Index} {b.Name} tag={b.Tag} pai={b.ParentIndex} pos={b.Translation}");
            if (verts == 0 || tris == 0) throw new Exception("modelo vazio");
            return 0;
        }
        if (path.EndsWith(".ytd", StringComparison.OrdinalIgnoreCase))
        {
            var ytd = new YtdFile();
            ytd.Load(data);
            var texs = ytd.TextureDict?.Textures?.data_items ?? Array.Empty<Texture>();
            Console.WriteLine($"OK ytd: texturas={texs.Length}");
            foreach (var t in texs) Console.WriteLine($"   {t.Name} {t.Width}x{t.Height} {t.Format} mips={t.Levels}");
            if (texs.Length == 0) throw new Exception("ytd vazio");
            return 0;
        }
        throw new Exception("extensão não suportada");
    }
}
