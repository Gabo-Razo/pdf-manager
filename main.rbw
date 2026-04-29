require 'gtk3'
require 'combine_pdf'
require 'prawn'
require 'fileutils'
require 'uri'

begin
  require 'poppler'
rescue LoadError
  puts "Advertencia: La gema 'poppler' no está instalada. El visor de PDF no funcionará correctamente."
  puts "Ejecuta: gem install poppler"
end

class OnlyPdfApp
  def initialize
    @root_dir = File.expand_path(__dir__)
    @pdf_dir = File.join(@root_dir, 'PDFS')
    FileUtils.mkdir_p(@pdf_dir)
    
    @archivos_cargados = []
        
    @pdf_documento_actual = nil
    @pagina_actual_pdf = 0
    @total_paginas_pdf = 0
    @zoom_multiplier = 1.0 
    
    configurar_css
    setup_ui
  end

  def configurar_css
    titulo_size = Gem.win_platform? ? "32px" : "22px"
    subtitulo_size = Gem.win_platform? ? "16px" : "13px"
    btn_padding = Gem.win_platform? ? "10px" : "6px"
    css = "
      window { background-color: #f8f9fa; }
      #titulo_principal { font-size: #{titulo_size}; font-weight: bold; color: #dc3545; margin-bottom: 10px; }
      #subtitulo { font-size: #{subtitulo_size}; color: #6c757d; margin-bottom: 30px; }
      
      button { font-size: 14px; font-weight: bold; padding: #{btn_padding}; border-radius: 5px; background-image: none; text-shadow: none; box-shadow: none; }
      button label { color: inherit; }
      
      button.menu-btn { background-color: #ffffff; color: #000000; border: 2px solid #dee2e6; margin-bottom: 10px; }
      button.menu-btn:hover { background-color: #dc3545; color: #ffffff; }
      
      button.accion { background-color: #28a745; color: #ffffff; margin-top: 10px; border: none; }
      button.accion:hover { background-color: #218838; color: #ffffff; }
      
      button.secundario { background-color: #e2e6ea; color: #000000; border: 1px solid #ced4da; }
      button.secundario:hover { background-color: #dae0e5; color: #000000; }
      
      button.peligro { background-color: #dc3545; color: #ffffff; border: none; }
      button.peligro:hover { background-color: #c82333; color: #ffffff; }
      
      textview { font-size: 13px; color: #333333; background-color: #ffffff; border: 2px dashed #adb5bd; }
      
      #area_visor { background-color: #e9ecef; border: 1px solid #ced4da; border-radius: 5px; }
      label.zoom_percentage { font-size: 13px; color: #333; font-weight: bold; }
    "
    provider = Gtk::CssProvider.new
    provider.load(data: css)
    Gtk::StyleContext.add_provider_for_screen(Gdk::Screen.default, provider, Gtk::StyleProvider::PRIORITY_USER)
  end

  def setup_ui
    @window = Gtk::Window.new("Only PDF")
    tamano = Gem.win_platform? ? [700, 800] : [520, 500]
    @window.set_default_size(*tamano)
    @window.set_window_position(:center)
    @window.signal_connect("destroy") { Gtk.main_quit }

    @stack = Gtk::Stack.new
    @stack.transition_type = :slide_left_right
    @stack.transition_duration = 300

    @stack.add_named(crear_menu_principal, "menu")
    @stack.add_named(crear_vista_trabajo("1️⃣ Una Imagen a PDF", :single_img), "single_img")
    @stack.add_named(crear_vista_trabajo("📚 Varias Imágenes a PDF", :multi_img), "multi_img")
    @stack.add_named(crear_vista_trabajo("🔗 Unir PDFs", :merge_pdf), "merge_pdf")
    @stack.add_named(crear_vista_visor("👁️ Visualizar PDF"), "view_pdf")

    @window.add(@stack)
    @window.show_all
    Gtk.main
  end

  # --- MENÚ ---

  def crear_menu_principal
    vbox = Gtk::Box.new(:vertical, 5)
    vbox.set_border_width(40)
    vbox.pack_start(Gtk::Label.new("").tap { |l| l.set_size_request(-1, 30) }, expand: false, fill: false, padding: 0)

    lbl_titulo = Gtk::Label.new("Only PDF")
    lbl_titulo.set_name("titulo_principal")
    
    lbl_sub = Gtk::Label.new("Selecciona una herramienta:")
    lbl_sub.set_name("subtitulo")

    vbox.pack_start(lbl_titulo, expand: false, fill: false, padding: 0)
    vbox.pack_start(lbl_sub, expand: false, fill: false, padding: 0)

    btn_single = Gtk::Button.new(label: "📄 Pasar una Imagen a PDF")
    btn_single.style_context.add_class("menu-btn")
    btn_single.signal_connect("clicked") { cambiar_pantalla("single_img", :single_img) }

    btn_multi = Gtk::Button.new(label: "📚 Varias Imágenes a PDF")
    btn_multi.style_context.add_class("menu-btn")
    btn_multi.signal_connect("clicked") { cambiar_pantalla("multi_img", :multi_img) }

    btn_merge = Gtk::Button.new(label: "🔗 Unir PDFs")
    btn_merge.style_context.add_class("menu-btn")
    btn_merge.signal_connect("clicked") { cambiar_pantalla("merge_pdf", :merge_pdf) }
    
    btn_view = Gtk::Button.new(label: "👁️ Visualizar PDF")
    btn_view.style_context.add_class("menu-btn")
    btn_view.signal_connect("clicked") { cambiar_pantalla("view_pdf", :view_pdf) }

    vbox.pack_start(btn_single, expand: false, fill: true, padding: 0)
    vbox.pack_start(btn_multi, expand: false, fill: true, padding: 0)
    vbox.pack_start(btn_merge, expand: false, fill: true, padding: 0)
    vbox.pack_start(btn_view, expand: false, fill: true, padding: 0)

    vbox
  end

  # --- VISTA ESTÁNDAR (IMÁGENES Y UNIR) ---

  def crear_vista_trabajo(titulo, modo)
    vbox = Gtk::Box.new(:vertical, 10)
    vbox.set_border_width(20)

    lbl_titulo = Gtk::Label.new(titulo)
    lbl_titulo.set_name("titulo_principal")
    vbox.pack_start(lbl_titulo, expand: false, fill: false, padding: 0)

    lbl_instruccion = Gtk::Label.new("Arrastra tus archivos al recuadro blanco de abajo:")
    vbox.pack_start(lbl_instruccion, expand: false, fill: false, padding: 0)

    tv = Gtk::TextView.new
    tv.editable = false
    tv.cursor_visible = false
    
    targets = [
      ["text/uri-list",              0, 0],
      ["text/plain",                 0, 1],
      ["application/x-kde-urilist", 0, 2],
      ["STRING",                     0, 3]
    ]
    tv.drag_dest_set(Gtk::DestDefaults::ALL, targets, :copy)
    tv.signal_connect("drag-data-received") do |_widget, context, _x, _y, data, _info, time|
      uris = data.uris
      if uris.nil? || uris.empty?
        raw = data.text || data.data&.pack('C*')&.force_encoding('UTF-8')
        uris = raw.to_s.split(/\r?\n/).map(&:strip).reject(&:empty?) if raw
      end
      procesar_arrastre(uris || [], modo)
      context.finish(success: true, delete: false, time: time)
    end
    
    instance_variable_set("@tv_#{modo}", tv)

    scroll = Gtk::ScrolledWindow.new
    scroll.add(tv)
    # CORRECCIÓN: expand y fill en true para que el recuadro ocupe todo el espacio disponible
    vbox.pack_start(scroll, expand: true, fill: true, padding: 5)

    hbox_btns = Gtk::Box.new(:horizontal, 10)
    
    btn_buscar = Gtk::Button.new(label: "📂 Explorador")
    btn_buscar.style_context.add_class("secundario")
    btn_buscar.signal_connect("clicked") { abrir_explorador(modo) }
    
    btn_limpiar = Gtk::Button.new(label: "🗑️ Limpiar Todo")
    btn_limpiar.style_context.add_class("peligro")
    btn_limpiar.signal_connect("clicked") do
      @archivos_cargados.clear
      actualizar_lista(modo)
    end
    
    hbox_btns.pack_start(btn_buscar, expand: true, fill: true, padding: 0)
    hbox_btns.pack_start(btn_limpiar, expand: true, fill: true, padding: 0)
    vbox.pack_start(hbox_btns, expand: false, fill: false, padding: 0)

    if modo != :single_img
      vbox.pack_start(Gtk::Label.new("Nombre del archivo final (sin .pdf):"), expand: false, fill: false, padding: 0)
      entry_nombre = Gtk::Entry.new
      instance_variable_set("@entry_#{modo}", entry_nombre)
      vbox.pack_start(entry_nombre, expand: false, fill: false, padding: 0)
    end

    btn_procesar = Gtk::Button.new(label: "🚀 CREAR PDF AHORA")
    btn_procesar.style_context.add_class("accion")
    btn_procesar.signal_connect("clicked") { procesar_archivos(modo) }
    vbox.pack_start(btn_procesar, expand: false, fill: false, padding: 10)

    btn_volver = Gtk::Button.new(label: "← Volver al Menú Principal")
    btn_volver.style_context.add_class("secundario")
    btn_volver.signal_connect("clicked") { @stack.set_visible_child_name("menu") }
    vbox.pack_start(btn_volver, expand: false, fill: false, padding: 0)

    vbox
  end

  # --- VISTA DEL VISOR DE PDF ---

  def crear_vista_visor(titulo)
    vbox = Gtk::Box.new(:vertical, 10)
    vbox.set_border_width(20)

    lbl_titulo = Gtk::Label.new(titulo)
    lbl_titulo.set_name("titulo_principal")
    vbox.pack_start(lbl_titulo, expand: false, fill: false, padding: 0)

    hbox_top = Gtk::Box.new(:horizontal, 10)
    
    btn_abrir = Gtk::Button.new(label: "📂 Abrir PDF")
    btn_abrir.style_context.add_class("secundario")
    btn_abrir.signal_connect("clicked") { abrir_explorador(:view_pdf) }
    
    @lbl_estado_visor = Gtk::Label.new("Arrastra un PDF aquí o usa el botón")
    @lbl_estado_visor.xalign = 0
    
    hbox_top.pack_start(btn_abrir, expand: false, fill: false, padding: 0)
    hbox_top.pack_start(@lbl_estado_visor, expand: true, fill: true, padding: 10)
    vbox.pack_start(hbox_top, expand: false, fill: false, padding: 5)

    @area_visor = Gtk::DrawingArea.new
    @area_visor.set_name("area_visor")
    visor_alto = Gem.win_platform? ? 550 : 300
    @area_visor.set_size_request(-1, visor_alto)
    
    targets_visor = [
      ["text/uri-list",              0, 0],
      ["text/plain",                 0, 1],
      ["application/x-kde-urilist", 0, 2],
      ["STRING",                     0, 3]
    ]
    @area_visor.drag_dest_set(Gtk::DestDefaults::ALL, targets_visor, :copy)
    @area_visor.signal_connect("drag-data-received") do |_widget, context, _x, _y, data, _info, time|
      uris = data.uris
      if uris.nil? || uris.empty?
        raw = data.text || data.data&.pack('C*')&.force_encoding('UTF-8')
        uris = raw.to_s.split(/\r?\n/).map(&:strip).reject(&:empty?) if raw
      end
      procesar_arrastre(uris || [], :view_pdf)
      context.finish(success: true, delete: false, time: time)
    end

    @area_visor.signal_connect("draw") do |widget, cr|
      dibujar_pagina_pdf(cr, widget.allocated_width, widget.allocated_height)
    end

    scroll_visor = Gtk::ScrolledWindow.new
    scroll_visor.add(@area_visor)
    vbox.pack_start(scroll_visor, expand: true, fill: true, padding: 5)

    vbox_pdf_controls = Gtk::Box.new(:vertical, 5)

    hbox_nav_pages = Gtk::Box.new(:horizontal, 10)
    
    @btn_prev = Gtk::Button.new(label: "◀ Anterior")
    @btn_prev.style_context.add_class("secundario")
    @btn_prev.sensitive = false
    @btn_prev.signal_connect("clicked") { cambiar_pagina(-1) }
    
    @lbl_paginacion = Gtk::Label.new("Página 0 / 0")
    
    @btn_next = Gtk::Button.new(label: "Siguiente ▶")
    @btn_next.style_context.add_class("secundario")
    @btn_next.sensitive = false
    @btn_next.signal_connect("clicked") { cambiar_pagina(1) }

    hbox_nav_pages.pack_start(@btn_prev, expand: true, fill: true, padding: 0)
    hbox_nav_pages.pack_start(@lbl_paginacion, expand: false, fill: false, padding: 10)
    hbox_nav_pages.pack_start(@btn_next, expand: true, fill: true, padding: 0)
    vbox_pdf_controls.pack_start(hbox_nav_pages, expand: false, fill: false, padding: 5)

    hbox_zoom = Gtk::Box.new(:horizontal, 10)
    
    @btn_zoom_out = Gtk::Button.new(label: "➖ Alejar")
    @btn_zoom_out.style_context.add_class("secundario")
    @btn_zoom_out.sensitive = false
    @btn_zoom_out.signal_connect("clicked") { cambiar_zoom(-0.2) }
    
    @lbl_zoom = Gtk::Label.new("100%")
    @lbl_zoom.style_context.add_class("zoom_percentage")
    
    @btn_zoom_reset = Gtk::Button.new(label: "🔄 Ajustar")
    @btn_zoom_reset.style_context.add_class("secundario")
    @btn_zoom_reset.sensitive = false
    @btn_zoom_reset.signal_connect("clicked") { reset_zoom }
    
    @btn_zoom_in = Gtk::Button.new(label: "➕ Acercar")
    @btn_zoom_in.style_context.add_class("secundario")
    @btn_zoom_in.sensitive = false
    @btn_zoom_in.signal_connect("clicked") { cambiar_zoom(0.2) }

    hbox_zoom.pack_start(@btn_zoom_out, expand: true, fill: true, padding: 0)
    hbox_zoom.pack_start(@lbl_zoom, expand: false, fill: false, padding: 10)
    hbox_zoom.pack_start(@btn_zoom_reset, expand: false, fill: false, padding: 0)
    hbox_zoom.pack_start(@btn_zoom_in, expand: true, fill: true, padding: 0)
    vbox_pdf_controls.pack_start(hbox_zoom, expand: false, fill: false, padding: 5)
    
    vbox.pack_start(vbox_pdf_controls, expand: false, fill: false, padding: 0)

    btn_volver = Gtk::Button.new(label: "← Volver al Menú Principal")
    btn_volver.style_context.add_class("secundario")
    btn_volver.signal_connect("clicked") do
      @pdf_documento_actual = nil
      @area_visor.queue_draw
      @stack.set_visible_child_name("menu")
    end
    vbox.pack_start(btn_volver, expand: false, fill: false, padding: 10)

    vbox
  end

  # --- LÓGICA DEL VISOR ---

  def cargar_pdf_en_visor(ruta)
    unless defined?(Poppler)
      return mostrar_msj("Error", "La gema 'poppler' no está instalada. No se puede visualizar el PDF.")
    end

    begin
      # ruta ya llega como path limpio (sin file://)
      ruta_limpia = ruta.strip
      if Gem.win_platform?
        uri = "file:///#{ruta_limpia.gsub('\\', '/')}"
      else
        uri = "file://#{ruta_limpia}"
      end
      
      @pdf_documento_actual = Poppler::Document.new(uri)
      @total_paginas_pdf = @pdf_documento_actual.n_pages
      @pagina_actual_pdf = 0
      @zoom_multiplier = 1.0 
      
      @lbl_estado_visor.text = "Visualizando: #{File.basename(ruta)}"
      actualizar_controles_visor
      actualizar_lbl_zoom
      @area_visor.queue_draw 
    rescue => e
      mostrar_msj("Error al leer PDF", "No se pudo abrir el documento: #{e.message}")
      @pdf_documento_actual = nil
    end
  end

  def cambiar_pagina(delta)
    nueva_pagina = @pagina_actual_pdf + delta
    if nueva_pagina >= 0 && nueva_pagina < @total_paginas_pdf
      @pagina_actual_pdf = nueva_pagina
      @zoom_multiplier = 1.0 
      actualizar_controles_visor
      actualizar_lbl_zoom
      @area_visor.queue_draw
    end
  end

  def cambiar_zoom(delta)
    nueva_escala = @zoom_multiplier + delta
    if nueva_escala >= 0.1 && nueva_escala <= 5.0 
      @zoom_multiplier = nueva_escala
      @area_visor.queue_draw
      actualizar_lbl_zoom
    end
  end
  
  def reset_zoom
    @zoom_multiplier = 1.0
    @area_visor.queue_draw
    actualizar_lbl_zoom
  end
  
  def actualizar_lbl_zoom
    percentage = (@zoom_multiplier * 100).to_i
    @lbl_zoom.text = "#{percentage}%"
  end

  def actualizar_controles_visor
    if @pdf_documento_actual
      @lbl_paginacion.text = "Página #{@pagina_actual_pdf + 1} / #{@total_paginas_pdf}"
      @btn_prev.sensitive = (@pagina_actual_pdf > 0)
      @btn_next.sensitive = (@pagina_actual_pdf < @total_paginas_pdf - 1)
      @btn_zoom_out.sensitive = true
      @btn_zoom_reset.sensitive = true
      @btn_zoom_in.sensitive = true
    else
      @lbl_paginacion.text = "Página 0 / 0"
      @btn_prev.sensitive = false
      @btn_next.sensitive = false
      @btn_zoom_out.sensitive = false
      @btn_zoom_reset.sensitive = false
      @btn_zoom_in.sensitive = false
    end
  end

  def dibujar_pagina_pdf(cr, width, height)
    cr.set_source_rgb(1.0, 1.0, 1.0)
    cr.paint
    
    return unless @pdf_documento_actual

    pagina = @pdf_documento_actual.get_page(@pagina_actual_pdf)
    return unless pagina

    w, h = pagina.size 
    
    viewport = @area_visor.parent
    viewport_w = viewport.allocated_width
    viewport_h = viewport.allocated_height
    
    escala_x = viewport_w.to_f / w
    escala_y = viewport_h.to_f / h
    escala_fit = [escala_x, escala_y].min
    
    escala_final = escala_fit * @zoom_multiplier
    
    # CORRECCIÓN: Se cambió `widget` por `@area_visor`
    @area_visor.set_size_request((w * escala_final).to_i, (h * escala_final).to_i)
    
    offset_x = 0
    offset_y = 0
    
    logical_w = w * escala_final
    logical_h = h * escala_final
    
    offset_x = (viewport_w - logical_w) / 2.0 if logical_w < viewport_w
    offset_y = (viewport_h - logical_h) / 2.0 if logical_h < viewport_h
    
    cr.translate(offset_x, offset_y)
    cr.scale(escala_final, escala_final)
    pagina.render(cr)
  end

  # --- LOGICA GENERAL DE PANTALLAS ---

  def cambiar_pantalla(nombre, modo)
    @modo_actual = modo
    @archivos_cargados.clear
    
    if modo == :view_pdf
      @pdf_documento_actual = nil
      @lbl_estado_visor.text = "Arrastra un PDF aquí o usa el botón"
      @area_visor.set_size_request(-1, Gem.win_platform? ? 550 : 300)
      
      actualizar_controles_visor
      @area_visor.queue_draw
    else
      actualizar_lista(modo)
      entry = instance_variable_get("@entry_#{modo}")
      entry.text = "mi_documento" if entry
    end

    @stack.set_visible_child_name(nombre)
  end

  def procesar_arrastre(uris, modo)
    archivos_validos = []
    
    uris.each do |uri|
      uri_limpia = uri.strip.chomp("\r").chomp("\n")
      next if uri_limpia.empty? || uri_limpia.start_with?('#')
      
      ruta = if Gem.win_platform?
        URI.decode_www_form_component(uri_limpia).sub(/^file:\/\/\//, '').gsub('/', '\\')
      else
        # Maneja: file:///ruta, file://localhost/ruta, file://hostname/ruta
        decoded = URI.decode_www_form_component(uri_limpia)
        decoded.sub(/^file:\/\/[^\/]*/,'')
      end
      next if ruta.empty? || !File.exist?(ruta)
      ext = File.extname(ruta).downcase
      
      if [:merge_pdf, :view_pdf].include?(modo) && ext == '.pdf'
        archivos_validos << ruta
      elsif [:single_img, :multi_img].include?(modo) && ['.jpg', '.jpeg', '.png'].include?(ext)
        archivos_validos << ruta
      end
    end
    
    if modo == :view_pdf && !archivos_validos.empty?
      cargar_pdf_en_visor(archivos_validos.last) 
    else
      @archivos_cargados.concat(archivos_validos)
      @archivos_cargados = [@archivos_cargados.last] if modo == :single_img && !@archivos_cargados.empty?
      actualizar_lista(modo)
    end
  end

  def actualizar_lista(modo)
    return if modo == :view_pdf 

    tv = instance_variable_get("@tv_#{modo}")
    return unless tv

    if @archivos_cargados.empty?
      tv.buffer.text = "\n\n   Esperando archivos..."
    else
      texto = @archivos_cargados.map.with_index { |f, i| "  #{i + 1}. #{File.basename(f)}" }.join("\n")
      tv.buffer.text = texto
    end
  end

  def abrir_explorador(modo)
    titulo = [:merge_pdf, :view_pdf].include?(modo) ? "Selecciona PDFs" : "Selecciona Imágenes (JPG/PNG)"
    filtro = Gtk::FileFilter.new
    
    if [:merge_pdf, :view_pdf].include?(modo)
      filtro.add_pattern("*.pdf")
    else
      filtro.add_pattern("*.jpg")
      filtro.add_pattern("*.jpeg")
      filtro.add_pattern("*.png")
    end

    dialog = Gtk::FileChooserDialog.new(
      title: titulo,
      parent: @window,
      action: :open,
      buttons: [["_Cancelar", :cancel], ["_Abrir", :accept]]
    )
    dialog.add_filter(filtro)
    dialog.select_multiple = (modo != :single_img && modo != :view_pdf)
    
    if dialog.run == :accept
      if modo == :view_pdf
        cargar_pdf_en_visor(dialog.filename)
      elsif modo == :single_img
        @archivos_cargados = [dialog.filename]
      else
        dialog.filenames.each { |f| @archivos_cargados << f }
      end
      actualizar_lista(modo)
    end
    dialog.destroy
  end

  def procesar_archivos(modo)
    if @archivos_cargados.empty?
      return mostrar_msj("Aviso", "¡Agrega al menos un archivo!")
    end

    begin
      case modo
      when :single_img
        ruta_img = @archivos_cargados.first
        nombre = File.basename(ruta_img, ".*")
        ruta_final = File.join(@pdf_dir, "#{nombre}.pdf")
        
        Prawn::Document.generate(ruta_final, margin: 0) do |pdf|
          pdf.image ruta_img, fit: [pdf.bounds.width, pdf.bounds.height], position: :center, vposition: :center
        end

      when :multi_img
        nombre = instance_variable_get("@entry_#{modo}").text.strip
        return mostrar_msj("Aviso", "Escribe un nombre.") if nombre.empty?
        
        ruta_final = File.join(@pdf_dir, "#{nombre}.pdf")
        
        Prawn::Document.generate(ruta_final, margin: 0) do |pdf|
          @archivos_cargados.each_with_index do |ruta, i|
            pdf.start_new_page unless i == 0
            pdf.image ruta, fit: [pdf.bounds.width, pdf.bounds.height], position: :center, vposition: :center
          end
        end

      when :merge_pdf
        nombre = instance_variable_get("@entry_#{modo}").text.strip
        return mostrar_msj("Aviso", "Escribe un nombre.") if nombre.empty?
        
        ruta_final = File.join(@pdf_dir, "#{nombre}.pdf")
        pdf_combinado = CombinePDF.new
        @archivos_cargados.each { |ruta| pdf_combinado << CombinePDF.load(ruta) }
        pdf_combinado.save(ruta_final)
      end

      mostrar_msj("¡Éxito!", "Proceso terminado con éxito.\nRevisa la carpeta /PDFS/ en el escritorio.")
      @archivos_cargados.clear
      actualizar_lista(modo)
      if Gem.win_platform?
        system("explorer #{@pdf_dir.gsub('/', '\\')}")
      else
        system("xdg-open '#{@pdf_dir}'")
      end
      
    rescue => e
      mostrar_msj("Error Crítico", "Error: #{e.message}")
    end
  end

  def mostrar_msj(titulo, msg)
    md = Gtk::MessageDialog.new(
      parent: @window,
      flags: :destroy_with_parent,
      type: :info,
      buttons: :ok,
      message: msg
    )
    md.title = titulo
    md.run
    md.destroy
  end
end

OnlyPdfApp.new