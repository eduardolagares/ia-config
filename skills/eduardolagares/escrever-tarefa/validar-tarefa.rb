#!/usr/bin/env ruby
# frozen_string_literal: true

# Checagem do documento de tarefa.
# Forma, uma frase de decisão por RF, fato repetido, cópia literal de RF
# no Cenário/UC/CA, numeração contínua, UC citado em CA, RF só negativo,
# pré-condição curta demais e termo curto convivendo com termo longo.
# Não decide paráfrase nem Q1–Q6. Isso fica no checklist e na releitura do gate.
# Uso: ruby validar-tarefa.rb CAMINHO.md

path = ARGV[0]
abort('uso: ruby validar-tarefa.rb CAMINHO.md') if path.nil? || path.empty?
abort("arquivo ilegível: #{path}") unless File.file?(path)

linhas = File.read(path).split("\n", -1)
linhas.pop if linhas.last == ''

erros = []

def marcar(erros, numero, mensagem)
  erros << "#{numero}: #{mensagem}"
end

SECAO_CENARIO = '### **Cenário:**'
SECAO_CORRESPONDENCIA = '### **Glossário técnico:**'
SECAO_REQUISITOS = '### **Requisitos funcionais:**'
SECAO_CASOS = '### **Casos de uso:**'
SECAO_IMPACTOS = '### **Impactos:**'
SECAO_CA = '### **Critérios de aceite para agentes de IA:**'

SECOES_OBRIGATORIAS = [
  SECAO_CENARIO,
  SECAO_REQUISITOS,
  SECAO_CASOS,
  SECAO_IMPACTOS,
  SECAO_CA
].freeze

SECOES_CONHECIDAS = ([SECAO_CORRESPONDENCIA] + SECOES_OBRIGATORIAS).freeze

PT_PT = %w[
  activo desactivado actualizar excepto utilizador ficheiro artefact
  secção factos correcto afectar ecrã reflectir desactualizado
].freeze

VAGAS = ['como hoje', 'padrão atual', 'o de sempre'].freeze

if linhas.empty? || linhas[0] != SECAO_CENARIO
  marcar(erros, 1, 'o arquivo deve começar com ### **Cenário:**')
end

encontradas = linhas.each_with_index.filter_map { |linha, indice| [linha, indice] if SECOES_CONHECIDAS.include?(linha) }
titulos = encontradas.map(&:first)
ordem_esperada_sem = SECOES_OBRIGATORIAS
ordem_esperada_com = [
  SECAO_CENARIO,
  SECAO_CORRESPONDENCIA,
  SECAO_REQUISITOS,
  SECAO_CASOS,
  SECAO_IMPACTOS,
  SECAO_CA
]
unless [ordem_esperada_sem, ordem_esperada_com].include?(titulos)
  marcar(erros, 1, "seções fora de ordem ou faltando: #{titulos.join(' | ')}")
end

linhas.each_with_index do |linha, indice|
  numero = indice + 1
  proxima = linhas[indice + 1]

  titulo_de_bloco = linha.match?(/\A### \*\*.+:\*\*\z/) ||
                    linha.match?(/\A\*\*(?!UC \d+ —).+:\*\*\z/) ||
                    linha.match?(/\A\*\*UC \d+ — .+/) ||
                    linha.start_with?('Relacionamento:')
  if titulo_de_bloco && proxima.to_s.empty?
    marcar(erros, numero, 'linha em branco entre título e corpo do mesmo bloco')
  end

  if linha.start_with?('- ') && proxima.to_s.empty? && linhas[indice + 2].to_s.start_with?('- ')
    marcar(erros, numero, 'linha em branco entre itens da mesma lista')
  end

  if linha.start_with?('- ') && proxima.to_s.empty? && linhas[indice + 2].to_s.start_with?('```mermaid')
    marcar(erros, numero, 'linha em branco entre o último passo e o diagrama')
  end

  if linha.match?(/\A\*\*[^*]+\*\*\z/) && !linha.match?(/\A\*\*UC \d+ — /) && !linha.end_with?(':**')
    marcar(erros, numero, 'agrupamento de RF ou CA precisa terminar com :**')
  end
end

inicio_casos = linhas.index('### **Casos de uso:**')
inicio_impactos = linhas.index('### **Impactos:**')
if inicio_casos && inicio_impactos
  ucs = linhas.each_with_index.select { |linha, indice| indice > inicio_casos && indice < inicio_impactos && linha.match?(/\A\*\*UC \d+ — /) }
  ucs.each do |_, indice|
    fim = linhas.index.with_index { |linha, i| i > indice && i < inicio_impactos && linha.match?(/\A\*\*UC \d+ — /) }
    fim ||= inicio_impactos
    trecho = linhas[indice...fim]
    if trecho.none? { |linha| linha.strip == 'flowchart LR' }
      marcar(erros, indice + 1, 'UC sem flowchart LR')
    end
    if trecho.any? { |linha| linha.include?('flowchart TD') || linha.include?('sequenceDiagram') }
      marcar(erros, indice + 1, 'UC com flowchart TD ou sequenceDiagram')
    end
  end
end

inicio_requisitos = linhas.index('### **Requisitos funcionais:**')
if inicio_requisitos
  linhas.each_with_index do |linha, indice|
    next unless indice > inicio_requisitos && linha.include?('sequenceDiagram')

    marcar(erros, indice + 1, 'sequenceDiagram só pode ficar no Cenário')
  end
end

if inicio_impactos
  fim_impactos = linhas.index.with_index { |linha, indice| indice > inicio_impactos && linha.start_with?('### ') } || linhas.length
  slugs = []
  linhas[(inicio_impactos + 1)...fim_impactos].each do |linha|
    next unless linha.start_with?('- ')

    texto = linha.sub(/\A- /, '')
    slug = texto.split(' — ', 2).first.to_s.strip
    slugs << slug
  end
  repetidos = slugs.group_by(&:itself).select { |_slug, lista| lista.size > 1 }.keys
  repetidos.each do |slug|
    marcar(erros, inicio_impactos + 1, "repositório repetido em Impactos: #{slug}")
  end
end

inicio_ca = linhas.index('### **Critérios de aceite para agentes de IA:**')
if inicio_ca
  linhas.each_with_index do |linha, indice|
    next unless indice > inicio_ca && linha.match?(/\A- CA \d+:\s*\z/)

    fim = linhas.index.with_index { |seguinte, i| i > indice && (seguinte.match?(/\A- CA \d+/) || seguinte.start_with?('**')) }
    fim ||= linhas.length
    trecho = linhas[indice...fim].join("\n")
    unless trecho.include?('Resultado esperado:')
      marcar(erros, indice + 1, 'CA estruturado sem Resultado esperado:')
    end
  end
end

texto = linhas.join("\n")
PT_PT.each do |palavra|
  next unless texto.match?(/\b#{Regexp.escape(palavra)}\b/i)

  marcar(erros, 1, "português europeu: #{palavra}")
end

VAGAS.each do |frase|
  indice = texto.downcase.index(frase)
  next unless indice

  numero = texto[0...indice].count("\n") + 1
  marcar(erros, numero, "referência vaga: #{frase}")
end

def frases_de_decisao(texto)
  sem_aspas = texto.gsub(/"[^"]*"/, '')
  sem_aspas.split(/(?<=[.!?])\s+/).map(&:strip).reject do |frase|
    frase.empty? || frase == 'O comportamento atual é mantido.'
  end
end

rfs = {}
linhas.each_with_index do |linha, indice|
  next unless (m = linha.match(/\A- RF (\d+) — (.+)\z/))

  numero_rf = m[1]
  corpo = m[2]
  rfs[numero_rf] = corpo
  frases = frases_de_decisao(corpo)
  next if frases.size < 2

  marcar(erros, indice + 1, "RF #{numero_rf} tem #{frases.size} frases de decisão")
end

vistos = {}
rfs.each do |numero_rf, corpo|
  frases_de_decisao(corpo).each do |frase|
    chave = frase.downcase.gsub(/[`]/, '')
    next if chave.length < 40

    if vistos[chave]
      marcar(erros, 1, "fato repetido no RF #{vistos[chave]} e no RF #{numero_rf}")
    else
      vistos[chave] = numero_rf
    end
  end
end

def tokens_de(texto)
  texto.downcase
       .gsub(/\(rf \d+\)/, ' ')
       .gsub(/\brf \d+\b/, ' ')
       .gsub(/`([^`]*)`/, ' \\1 ')
       .gsub(/[^\p{L}\p{N}_]+/u, ' ')
       .split
end

def sequencias_de(tokens, tamanho)
  return [] if tokens.size < tamanho

  (0..(tokens.size - tamanho)).map { |inicio| tokens[inicio, tamanho] }
end

sequencias_de_rf = rfs.values.flat_map do |corpo|
  corpo.split(/(?<=[.!?])\s+/).reject { |frase| frase.strip == 'O comportamento atual é mantido.' }
       .flat_map { |frase| sequencias_de(tokens_de(frase), 5) }
end.uniq

def marca_copia(erros, linhas, faixa, sequencias_de_rf, mensagem)
  linhas.each_with_index do |linha, deslocamento|
    indice = faixa.begin + deslocamento
    next if linha.strip.empty? || linha.start_with?('```') || linha.strip == 'flowchart LR'

    achou = sequencias_de(tokens_de(linha), 5).any? { |sequencia| sequencias_de_rf.include?(sequencia) }
    marcar(erros, indice + 1, mensagem) if achou
  end
end

inicio_cenario = linhas.index(SECAO_CENARIO)
inicio_correspondencia = linhas.index(SECAO_CORRESPONDENCIA)
fim_prosa_cenario = inicio_correspondencia || inicio_requisitos
if inicio_cenario && fim_prosa_cenario
  marca_copia(
    erros,
    linhas[(inicio_cenario + 1)...fim_prosa_cenario],
    (inicio_cenario + 1)...fim_prosa_cenario,
    sequencias_de_rf,
    'Cenário copia texto de RF'
  )
end

if inicio_casos && inicio_impactos
  marca_copia(erros, linhas[(inicio_casos + 1)...inicio_impactos], (inicio_casos + 1)...inicio_impactos, sequencias_de_rf, 'UC copia texto de RF')
end

if inicio_ca
  marca_copia(erros, linhas[(inicio_ca + 1)..], (inicio_ca + 1)..linhas.length, sequencias_de_rf, 'CA copia texto de RF')
end

if inicio_cenario && fim_prosa_cenario
  identificadores_do_cenario = linhas[(inicio_cenario + 1)...fim_prosa_cenario].join("\n").scan(/`([^`]+)`/).flatten
  sequencias_do_cenario = sequencias_de(identificadores_do_cenario, 3)
  rfs.each do |numero_rf, corpo|
    identificadores_do_rf = corpo.scan(/`([^`]+)`/).flatten
    next if sequencias_do_cenario.none? { |sequencia| sequencias_de(identificadores_do_rf, 3).include?(sequencia) }

    marcar(erros, inicio_cenario + 1, "Cenário repete identificadores do RF #{numero_rf}")
  end
end

# Numeração contínua de RF a partir de 1
numeros_rf = rfs.keys.map(&:to_i).sort
unless numeros_rf.empty? || numeros_rf == (1..numeros_rf.size).to_a
  marcar(erros, 1, "numeração de RF deve ser contínua a partir de 1 (encontrou: #{numeros_rf.join(', ')})")
end

# Numeração contínua de CA a partir de 1
numeros_ca = []
linhas.each do |linha|
  next unless (m = linha.match(/\A- CA (\d+)(?: —|:)/))

  numeros_ca << m[1].to_i
end
numeros_ca = numeros_ca.uniq.sort
unless numeros_ca.empty? || numeros_ca == (1..numeros_ca.size).to_a
  marcar(erros, 1, "numeração de CA deve ser contínua a partir de 1 (encontrou: #{numeros_ca.join(', ')})")
end

# Todo UC n precisa de pelo menos um CA que cite UC n
if inicio_casos && inicio_impactos && inicio_ca
  texto_ca = linhas[(inicio_ca + 1)..].join("\n")
  linhas[(inicio_casos + 1)...inicio_impactos].each_with_index do |linha, _|
    next unless (m = linha.match(/\A\*\*UC (\d+) — /))

    numero_uc = m[1]
    next if texto_ca.match?(/\bUC #{numero_uc}\b/)

    marcar(erros, 1, "UC #{numero_uc} sem CA que cite UC #{numero_uc}")
  end
end

# RF só negativo/implícito: corpo nega participação/definição sem critério positivo próprio
rfs.each do |numero_rf, corpo|
  baixo = corpo.downcase
  so_negativo = baixo.match?(/\bnão (define|determina|conta|substitui|é o critério|faz parte)\b/) ||
                baixo.match?(/\bnão define participação\b/)
  next unless so_negativo
  next if baixo.match?(/\b(quando|se |entra quando|aparece quando|grava|mostra|exige|recusa)\b/)

  marcar(erros, 1, "RF #{numero_rf} só negativo/implícito; remova ou funda no RF positivo")
end

# CA estruturado: Pré-condições com menos de 8 palavras
if inicio_ca
  linhas.each_with_index do |linha, indice|
    next unless indice > inicio_ca
    next unless (m = linha.match(/\A\s*- Pré-condições:\s*(.+)\z/))

    palavras = tokens_de(m[1])
    next if palavras.size >= 8

    marcar(erros, indice + 1, 'Pré-condições com menos de 8 palavras')
  end
end

# Termo longo e forma curta convivendo (ex.: "carga de migração Santos" vs "carga Santos")
texto_minusculo = texto.downcase
[
  ['carga de migração santos', 'carga santos'],
  ['pessoa da referência', 'pessoa legada'],
  ['acesso à catraca', 'passagem']
].each do |longo, curto|
  next unless texto_minusculo.include?(longo) && texto_minusculo.include?(curto)

  # evita falso positivo se o curto é substring do longo
  next if longo.include?(curto)

  marcar(erros, 1, "termo inconsistente: use só \"#{longo}\" (encontrou também \"#{curto}\")")
end

if erros.empty?
  puts 'ok'
  exit 0
end

erros.each { |erro| warn erro }
exit 1
